# Small Writer 1.4（6）

2026年12月8日。iPhone／iPad用のArchiveのみ作成。MacのArchive・審査中ビルドは変更しない。

## 変更点

- 作品名・章名をクリック／タップしても元の文字を保持。
- 章を開いただけでは本文に自動フォーカスを当てず、明示的な操作で編集を開始。
- 閲覧中、本文の先頭／末尾からさらに引っ張る操作で前章／次章へ移動。
- iPhoneの保存位置復元・遅延通知とカーソル選択の競合を抑止。
- iPhone／iPadの作品一覧を下へ引っ張ってiCloud同期。状況表示、重複防止、オフ時の設定画面表示。
- Plusと共通の章名保持・Returnによる本文移動・章の右クリックからの追加と削除・読書操作改善を含む（既存の未配信変更を保持）。

## 検証・制限

Mac／iOS Simulatorビルド成功。Plusの分離したMac検証環境でタイトル保持・明示クリックとReturnでの本文編集・途中位置カウント・章切替後の非フォーカスを確認。sandbox付きWebKitのMarkdown編集・Undo／Redo・途中位置取得も確認。iPhone実機での長文選択／貼り付けと章端の引っ張り操作、引っ張りiCloud同期は未検証。全てのカーソル飛びが解消したと断定しない。

## Archive結果

2026年12月8日、署名付きRelease Archive成功。コード署名検証成功、本体とdSYMの全UUID一致を確認。App Store Connectへの送信・審査提出は行っていない。

- iOS: `~/Library/Developer/Xcode/Archives/2026-12-08/Small Writer iOS 1.4 (6).xcarchive`

## App Store更新文案

タイトルを編集するときに元の文字が消えないようにしました。章を開いた際のカーソル表示と長文の選択操作を改善し、閲覧中に本文の端を引っ張って前後の章へ移動できるようにしました。作品一覧を下へ引っ張るiCloud同期にも対応しました。

English: Titles now retain their text when editing. Improved chapter-opening focus and long-text selection, added pull gestures at manuscript edges to move between chapters, and added pull-to-sync in the work list.

## Distribute結果

2026年12月8日9:35 JSTまでにiOSのApp Store Connectへのアップロード成功。各送信ログで`Upload succeeded`・`EXPORT SUCCEEDED`を確認。Apple側で処理中。審査提出は行っていない。無印Macの送信は行っていない。

## Mac版Archive追加

2026年12月8日、Mac版1.4（6）の署名付きRelease Archiveも成功。arm64・x86_64の本体／dSYM UUID一致と署名検証を確認。

- `~/Library/Developer/Xcode/Archives/2026-12-08/Small Writer Mac 1.4 (6).xcarchive`
- Mac版のアップロード・審査取り下げ・再申請は未実施。審査中の提出物は変更していない。

冒頭の「iOSのみ」は先行作業時点の記録です。
