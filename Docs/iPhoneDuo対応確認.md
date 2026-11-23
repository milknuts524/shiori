# iPhone Duo対応の事前確認

> 2026年11月21日更新：Duoシミュレータでの開閉・回転・入力・再起動後の保存・主要シートのテストが完了。最新結果は[iPhone Duo 動作検証](iPhoneDuo-Verification.md)を参照。以下は準備時点の記録。

確認日：2026年11月5日

## 結論

コード構成からは対応を進められると判断する。ただし、iPhone Duoでの動作確認や最適化の完了を意味しない。

## 確認した環境

使用中のXcodeは26.4.1（17E202）。インストール済みiOSランタイムは26.4.1。現在のsimctlにはiPhone Duoのデバイスタイプがないため、Duo専用の折りたたみ・展開テストは実施していない。XcodeやSDKの更新、プロジェクト設定の変更は今回行っていない。

## 対応しやすい点

SwiftUIのNavigationSplitViewと標準ツールバーを使用している。画面幅が狭い場合は執筆・資料をメニューにまとめ、広い場合はタブを表示する。UIScreen.mainによる固定サイズ指定や、iPhone／iPadという端末種類での画面分岐は見つからなかった。本文表示はUITextViewを使用し、端末固有の画面サイズを前提にしていない。

## 残る確認項目

- iPhoneは現状縦向きのみの設定。Duoの各姿勢・回転への対応方針を見直す。
- iOS 27.1以降で縦方向に配置される標準バーと、独自の横並びタブの組合せ。
- 外側／内側ディスプレイの切替中の本文、資料、章選択、読書位置の保持。
- カメラとステータスバーによる非対称のセーフエリア。
- キーボードと入力補助バー、最大文字サイズ、狭いウィンドウでの表示。
- しおり・検索・章管理・ファイル保存／復元のシート表示と操作。
- 開閉と入力が重なった場合の自動保存、再起動後の原稿保持。

## 次の検証環境

AppleはXcode 27.1のiPhone Duoシミュレータによる検証を案内している。iOS 26 SDKでビルドしたアプリは互換表示で動作する案内があるが、Small Writer個別の動作を保証するものではない。全面表示への最適化はiOS 27.1以降で再ビルドし、実際の各姿勢を確認して判断する。

参考：Apple公式
https://developer.apple.com/iphone-duo/prepare/
https://developer.apple.com/videos/play/tech-talks/111461/


## 2026年11月20日：Xcode 27.2で対応準備

- Xcode 27.2（27B52）を`/Applications/Xcode-27.app`に配置。macOS 26.7.1のまま利用可能。
- 初回使用許諾・コンポーネント準備を確認。`DEVELOPER_DIR`をビルドコマンドごとに指定し、システム全体のXcode選択や旧Xcodeは変更していない。
- SDK 27.2でiOSシミュレータ用とMac用の署名なしビルド成功。UIテストターゲットのbuild-for-testingも成功（テストの実行はまだ）。
- Launch Screen生成あり、iPad全4方向、Full Screen強制なし。SwiftUI WindowGroup/scenePhaseを使用。
- iPhoneの許可方向を縦＋左右横向きに変更。iPad全方向は維持。
- iOS 27では執筆/資料の切替に標準メニューを使う。iOS 26以前は従来の幅別メニュー/横並びタブを維持。
- iOSでシートを狭く表示できるよう、しおり、章管理、検索、Info、同期設定の最小サイズ指定をMacだけに限定。
- AppleのXcode同梱App Resizabilityスキルで全7ソースを監査。UIScreen.main、端末種別による配置分岐、向きによる配置計算、旧AppDelegateライフサイクル、非対称safe areaの誤計算は検出されなかった。
- 新規UIテスト`testRotationKeepsDraftAndChapter`を追加。本文入力中の左右回転、資料の保持、切替、再起動後の本文を検証する。これは開閉のテストそのものではない。

### 変更ファイルと対象

- project.pbxproj：iPhoneの回転許可。
- NovelView.swift：iOS 27の切替メニュー、しおり/章管理シートの寸法。
- SmallWriterApp.swift：検索シートの寸法。
- InfoView.swift：Infoシートの寸法。
- CloudSync.swift：同期設定シートの寸法のみ。同期・保存プロトコルは変更しない。
- PositionEditor.swift / Library.swift / LibraryStore.swift：監査対象APIなし。編集しない。
- UITests/SmallWriterUITests.swift：回転と原稿保持の検証を追加。

### 未確認

iOS 27.2ランタイム（arm64、約8.32GB）の取得中。Duoの機種定義はあるが、ランタイム導入前なのでDuoでの実行、折りたたみ/展開、内外画面、縦配置バー、キーボード、各シート操作はまだ確認していない。上記ビルド成功だけで「Duo最適化完了」とはしない。

ランタイム導入後、専用のDuoシミュレータで回転テストを実行し、Device Hubの開閉操作で本文・章・資料・しおり・入力中の状態保持を確認する。
