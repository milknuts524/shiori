# Small Writer 1.5（7）

2026年12月13日。Mac／iOS共通の修正版。

## 変更点

- Mac通常テキストの本文再設定でカーソルが章末へ飛ぶ経路を修正。不要な再設定を防ぎ、必要な差し替えでも選択範囲・表示位置を保持。
- Macの章切替時にエディタを無効化し、delegate・監視・メニュー処理を解除。破棄済みエディタへの予約処理と通知を抑止。
- 作品タイトル・章タイトルの編集欄をモデルへの直接バインディングに変更。フォーカス時の消去と空のローカル下書きを経由する処理を撤去。
- 前回1.4の操作改善も含む。

## 検証と制限

旧方式で126,892文字の末尾へ選択位置が移ることを確認。両版のAppKit部品で1,000回の状態更新と100回のエディタ作成・破棄テストを実施。Plusの分離したMac検証環境で1,000行の本文を途中修正し、自動保存後の追記位置を確認。元の長時間編集後のEXC_BAD_ACCESSは未再現で、章切替クラッシュの解消を断定しない。

## App Store更新文案

Macで編集中のカーソル位置が移動する問題を修正しました。章を切り替える際の安定性を改善し、作品名・章名を編集するときに文字が消えないようにしました。

English: Fixed editing-position changes on Mac, improved stability when switching chapters, and preserved work and chapter titles when editing.

## Archive・GitHub

2026年12月13日、iOS・Mac両方のRelease Archive成功。署名と本体／dSYMのUUID一致を確認。App Store Connectへの送信・審査提出は未実施。

- Archive対象ソース：`09e9f26`
- iOS: `~/Library/Developer/Xcode/Archives/2026-12-13/Small Writer iOS 1.5 (7).xcarchive`
- macOS: `~/Library/Developer/Xcode/Archives/2026-12-13/Small Writer macOS 1.5 (7).xcarchive`

タイトル欄の共通実装を直接バインディングへ変更。PlusのMac検証用アプリで、作品名のクリック・末尾への加筆・別欄へ移動して再クリックした後も元の作品名が残ることを確認。

## Distribute結果（2026年12月13日）

iOS・MacともApp Store Connectへの送信成功。13:55 JSTまでに両ログの`Upload succeeded`／`EXPORT SUCCEEDED`を確認。Apple側で処理中。審査提出・既存申請の取り下げは行っていない。

### 申請用（iOS）

作品名・章名の編集時に文字が消える問題を修正しました。

### 申請用（Mac）

編集中にカーソルが章末へ移動する問題を修正しました。章切替時の安定性を改善し、作品名・章名の編集時に文字が消える問題を修正しました。

## 審査提出結果（2026年12月13日）

App Store ConnectでiOS・Macの1.5（7）を選択し、変更点を設定して審査提出。各プラットフォームの「1項目が提出されました」と「審査待ち」を確認。自動リリース設定を維持。

Macの旧1.0提出（ビルド1.3（5））は取り下げ、バージョン1.5／ビルド7に差し替えた。サインイン不要のアプリ仕様に合わせ、iOS・Macの「サインインが必要です」をオフにした。Macの審査メモも新しい版に合わせて更新。
