# iPhone Duo 動作検証

確認日：2026年11月21日。無料版 Small Writer。

## 環境

- Xcode 27.2、iOS 27.2 Duo専用ランタイム（24B91016s）。
- 既存Duoを複製した専用端末 Small Writer Duo Check（116D347F-E63A-47E5-AC47-2B94E30E5A17）。
- 最小対応iOS 17/macOS 14を維持。各コマンドでDEVELOPER_DIRを指定し、システム全体のXcode選択は変更しない。
- 実機・既存シミュレータの原稿データは変更しない。

## 実装

- 展開して十分な幅があるときは、左に本文、右上・右下に独立した資料パネルを表示。上下それぞれでプロット・アイデア・メモを選び、作品の既存資料を直接編集する。
- 狭い画面では従来のセクション切替。広いiPadにも同じレイアウトを適用。資料パネルはツールバーから非表示にでき、上下の選択は端末内に保存する。
- 資料の検索結果は一致する右側パネルへ移動し、表示されていなければ上側の選択を切り替える。
- iPhoneは縦と左右横向きを許可。iPad全4方向は維持。
- iOS 27では資料切替を標準メニューにし、縦ツールバーに横並びの独自タブを詰め込まない。iOS 26以前は従来の配置を維持。
- しおり・章管理・Info・検索・同期設定の最小シート寸法はMacだけに限定。
- 保存・同期プロトコルは変更しない。

## 成功したUIテスト

1. testRotationKeepsDraftAndChapter：本文入力中の左右回転、プロットへの切替・回転、再起動後の本文一致。
2. testDuoFoldingKeepsLiveDraft：閉じた状態で入力、Device HubでOpen、タップし直さず追記、Closed、さらに追記、再起動後の全文一致。幅466ptから展開で増加し、閉じると466ptに戻ることも検証。
3. testAdaptiveEditorSheets：半開きの広い画面で章管理・しおり追加/一覧・使い方・同期設定・作品横断検索を開閉して本文に戻る。同期はオフを維持。

いずれもTEST SUCCEEDED。テスト準備では先頭ツールバーボタンを戻ると仮定せず、BackButtonを優先する。

### 上下資料パネル追加後の確認

拡張したtestDuoFoldingKeepsLiveDraftもTEST SUCCEEDED（2026-11-21 09:37、Test-Small Writer-2026.11.21_09-35-40-+0900.xcresult）。本文入力→展開→追記→上下の資料を別々に編集→上をプロット/アイデアに切替→検索結果を上に表示→本文へ戻る→折りたたみ→タップし直さず同じ挿入位置へ追記→再起動後の全文一致を確認した。

専用シミュレータの保存DBを読み取り、本文とプロット・アイデア・メモの全3資料が独立して保存されていることも確認した。画面幅変化時のcolumnVisibility再代入をやめ、iOS標準のprominentDetail配置にすることで、開閉に伴うキーボード消失を解消した。保存方式は変更していない。

追加後のtestAdaptiveEditorSheetsも成功。testRotationKeepsDraftAndChapterは新しいサイドバーのオーバーフローと資料パネルの表示切替にテスト手順を対応させ、再実行で成功（Test-Small Writer-2026.11.21_09-40-56-+0900.xcresult）。iOS ReleaseとmacOSのビルドも成功した。Duo実機での確認は未実施。

## 目視確認

- [本文と上下の資料を同時表示](Screenshots/Duo-Three-Pane.png)
- [開いた状態・入力中](Screenshots/Duo-Open-Keyboard.png)
- [閉じた状態・入力中](Screenshots/Duo-Closed-Keyboard.png)
- [半開き](Screenshots/Duo-Partially-Open.png)

本文・章操作・保存欄・入力補助・キーボード・縦ツールバーに欠けや重なりは見つからなかった。閉じた状態では入力補助の一部がOS標準のオーバーフローに入る。

Duoではapp.screenshot()やprimaryが非アクティブな外側画面を撮り、黒くなる場合がある。内側の証拠はsimctlのdisplay=3で取得した。アプリの黒画面ではない。

## 開閉テストの再実行

開閉テストはDevice Hubの操作が必要なため、通常のテストではスキップする。

```sh
DEVELOPER_DIR=/Applications/Xcode-27.app/Contents/Developer TEST_RUNNER_SW_DUO_FOLD_TEST=1 xcodebuild \
  -project 'Small Writer.xcodeproj' -scheme 'Small Writer' \
  -destination 'platform=iOS Simulator,id=116D347F-E63A-47E5-AC47-2B94E30E5A17' \
  -only-testing:SmallWriterUITests/SmallWriterUITests/testDuoFoldingKeepsLiveDraft \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

Closedから開始し、DUO_WAIT_OPENでOpen、DUO_WAIT_CLOSEDでClosedを押す。各待機は90秒。

## 残る確認

Duo実機、実機でのiCloud同期、各保存先へのファイル出力、最大文字サイズ、全てのIME・姿勢の組み合わせは未確認。シミュレータでの基本的な開閉・回転・入力・再起動後の保存・主要シートの検証が完了した段階。
