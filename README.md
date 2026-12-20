# BPlist2Xcode

`.loctable`、`.strings`、`.sfl4` をダブルクリックすると、Xcodeのplistビューアで開くmacOSアプリです。

macOSに含まれるローカライズ文字列の確認や、自分のアプリのローカライズチェックに便利です。

## できること

- ファイルを一時フォルダに `.plist` としてコピーし、Xcodeで開きます（元のファイルは変更しません）
- テキスト形式の `.strings` は、XML形式のplistに変換します（コメントは消えます）
- `NSKeyedArchiver` で保存されたファイル（`.sfl4` など）は、参照をたどって通常の辞書・配列に展開します。ブックマークのデータは、保存されているパスの文字列に置き換えます
- 同じ名前のファイルは `Name.plist`、`Name 2.plist`、`Name 3.plist` の順に保存します
- Xcodeに渡したら自動で終了します。Dockにアイコンは出ません
- 開けなかった場合は、ファイル名と原因をアラートで表示します

## 対応ファイル

| 拡張子 | UTI |
|---|---|
| `.loctable` | `com.cocolog-nifty.quicktimer.loctable` |
| `.strings` | `com.apple.xcode.strings-text` |
| `.sfl4` | `com.cocolog-nifty.quicktimer.sfl4`（独自に定義） |

## 必要な環境

- macOS 26.6以降
- Xcode（`/Applications/Xcode.app` にあること）

## インストール

1. Xcodeでビルドします（App Sandboxは無効にします）
2. `BPlist2Xcode.app` を `/Applications` にコピーします
3. Launch Servicesに登録します

```sh
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/BPlist2Xcode.app
```

4. Finderで対象ファイルの「情報を見る」を開き、「このアプリケーションで開く」で `BPlist2Xcode` を選んで「すべてを変更」をクリックします

## 注意

- 閲覧用のアプリです。Xcodeで編集して保存しても、元のファイルには反映されません
- キーアーカイブの展開結果は元に戻せません（非公開クラスは `_class` にクラス名を残して展開します）
- 拡張子ではなく、ファイルの中身（`$archiver` が `NSKeyedArchiver`）を見て展開するかどうかを決めています
- UIDの番号は、OSが返すオブジェクトの表示文字列から読み取っています。OSの更新で展開されなくなった場合は、`KeyedArchive.swift` の `uid(_:)` を確認してください
- コピーしたファイルは `$TMPDIR/com.cocolog-nifty.quicktimer.bplist2xcode/` に保存されます

## 対応ファイルを増やすには

中身がplist形式のファイルなら、`Info.plist` の編集だけで追加できます。

- 独自の型：`UTImportedTypeDeclarations` に型を追加し、そのUTIを `CFBundleDocumentTypes` にも追加します
- 既存のUTIがある型：`CFBundleDocumentTypes` に追加します

## 作者について

このアプリのコード（`AppDelegate.swift`、`KeyedArchive.swift`）とREADMEは、AnthropicのAI「Claude」が書きました。
仕様の検討、ビルド、動作確認はリポジトリの作者が行っています。
