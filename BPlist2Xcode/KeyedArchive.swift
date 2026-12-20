// Written by Claude (Anthropic)
import Foundation

/// NSKeyedArchiver形式のplistを、$objects の参照（CF$UID）をたどって
/// 通常の辞書・配列の構造に展開する。クラスは不要なので非公開クラスでも読める。
enum KeyedArchive {

    static func isArchive(_ plist: Any) -> Bool {
        guard let root = plist as? [String: Any] else { return false }
        return root["$archiver"] as? String == "NSKeyedArchiver"
            && root["$objects"] is [Any]
            && root["$top"] is [String: Any]
    }

    /// 展開した結果（辞書か配列）。キーアーカイブでなければ nil
    static func resolve(_ plist: Any) -> Any? {
        guard isArchive(plist),
              let root = plist as? [String: Any],
              let objects = root["$objects"] as? [Any],
              let top = root["$top"] as? [String: Any] else { return nil }

        let resolver = Resolver(objects: objects)
        let result: Any
        if top.count == 1, let only = top.values.first {
            result = resolver.convert(only)
        } else {
            result = resolver.convert(top)
        }
        // plistの最上位は辞書か配列にそろえる
        if result is [String: Any] || result is [Any] { return result }
        return ["root": result]
    }

    /// CF$UID から番号を取り出す。UIDでなければ nil
    fileprivate static func uid(_ object: Any) -> Int? {
        if let dict = object as? [String: Any] {
            // XMLに変換されたUIDは {"CF$UID": n} の形になる
            if dict.count == 1, let n = dict["CF$UID"] as? Int { return n }
            return nil
        }
        if object is String || object is NSNumber || object is Data
            || object is Date || object is [Any] { return nil }

        // バイナリplistから読んだUIDは非公開型。
        // 表示は "<CFKeyedArchiverUID 0x...>{value = 16}"
        let text = String(describing: object)
        guard text.contains("CFKeyedArchiverUID"),
              let range = text.range(of: #"value = (\d+)"#, options: .regularExpression) else { return nil }
        return Int(text[range].dropFirst("value = ".count))
    }
}

private final class Resolver {
    let objects: [Any]
    private var visiting = Set<Int>()

    init(objects: [Any]) { self.objects = objects }

    func value(at index: Int) -> Any {
        guard objects.indices.contains(index) else { return "<invalid ref #\(index)>" }
        if visiting.contains(index) { return "<circular ref #\(index)>" }
        visiting.insert(index)
        defer { visiting.remove(index) }
        return convert(objects[index])
    }

    func convert(_ object: Any) -> Any {
        if let index = KeyedArchive.uid(object) { return value(at: index) }
        if let array = object as? [Any] { return array.map { convert($0) } }
        if let data = object as? Data, let path = bookmarkPath(data) { return path }
        guard let dict = object as? [String: Any] else { return object }
        return convertDictionary(dict)
    }

    /// ブックマークデータ（先頭が "book"）に保存されているパス。読めなければ nil。
    /// 今の場所を探す resolve はせず、保存されたパスを読むだけ（ディスクには触れない）
    private func bookmarkPath(_ data: Data) -> String? {
        guard data.count > 4, data.prefix(4) == Data("book".utf8) else { return nil }
        return URL.resourceValues(forKeys: [.pathKey], fromBookmarkData: data)?.path
    }

    private func className(of dict: [String: Any]) -> String? {
        guard let ref = dict["$class"], let index = KeyedArchive.uid(ref),
              objects.indices.contains(index),
              let info = objects[index] as? [String: Any] else { return nil }
        return info["$classname"] as? String
    }

    private func convertDictionary(_ dict: [String: Any]) -> Any {
        // NSDictionary
        if let keys = dict["NS.keys"] as? [Any], let values = dict["NS.objects"] as? [Any] {
            var result: [String: Any] = [:]
            for (key, value) in zip(keys, values) {
                result["\(convert(key))"] = convert(value)
            }
            return result
        }
        // NSArray / NSSet
        if let values = dict["NS.objects"] as? [Any] { return values.map { convert($0) } }
        // NSString / NSData / NSDate
        if let string = dict["NS.string"] { return convert(string) }
        if let data = dict["NS.data"] { return convert(data) }
        if let time = dict["NS.time"] as? Double { return Date(timeIntervalSinceReferenceDate: time) }
        // NSURL（baseがないものは相対パスの文字列だけにする）
        if let relative = dict["NS.relative"] {
            let base = dict["NS.base"].map { convert($0) }
            if base == nil || (base as? String) == "$null" { return convert(relative) }
        }

        // それ以外（非公開クラスなど）は、クラス名を _class に残して中身を展開
        var result: [String: Any] = [:]
        if let name = className(of: dict) { result["_class"] = name }
        for (key, value) in dict where key != "$class" {
            result[key] = convert(value)
        }
        return result
    }
}
