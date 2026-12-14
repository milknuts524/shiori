# Small Writer 1.6（8）

2026年12月14日。iOS・Mac共通。

## 変更点

- iCloudの状態変更通知を受けただけでユーザーのオン設定をオフに保存していた処理を撤去。オン設定は手動でオフにするまで保持。
- 利用不能や通信障害では設定を保持し、同期を一時停止。状態変更通知後に自動再確認。同期待ちのタイマー・手動同期も引き続き使用。
- 同期セッション中のアカウント変更通知を世代で識別し、古いセッションを中断。保存済みアカウントIDとの照合と送信・受信前後の確認を維持し、別アカウントへの送信を防止。
- 一覧ツールバー・作品メニュー・同期設定にオン／オフ状態を表示。斜線付き雲=オフ、塗り雲=オン、回転矢印=同期中、感嘆符=オンのまま確認待ち。オンは同期完了を意味しない。
- 再起動時のステータスも保存済みオン設定を反映し、「オフ」と誤表示しない。

既にオフで保存された設定は、手動操作との区別ができないため自動でオンに変更しない。修正版で一度有効にする必要がある。

## 検証

実際のCloudSync通知処理を用い、ネットワーク通信を行わないテストで20回のCKAccountChanged後もオン設定が保持されること、新しいStoreでの設定復元、手動オフの保持、状態アイコンの分岐・SF Symbolsの存在を検証。別のApple Accountへの実切替・一時停止からの実サーバー同期再開は未検証。

## App Store更新文案

iCloud同期をオンにした設定が意図せずオフになる問題を修正しました。雲アイコンでオン・オフ・同期中・確認が必要な状態を見分けられるようになりました。

English: Fixed iCloud sync unexpectedly switching off. Cloud icons now distinguish enabled, disabled, syncing, and attention-needed states.

## Archive・Distribute

iOS・Macとも2026年12月14日にRelease Archive成功。署名と本体／dSYM UUID一致を確認。8:56 JSTまでに両送信ログでUpload succeeded／EXPORT SUCCEEDEDを確認。Apple側で処理中。審査提出は行っていない。

- Archive対象ソース：`1e392f9`
- iOS: `~/Library/Developer/Xcode/Archives/2026-12-14/Small Writer iOS 1.6 (8).xcarchive`
- macOS: `~/Library/Developer/Xcode/Archives/2026-12-14/Small Writer macOS 1.6 (8).xcarchive`

分離したPlusのMac検証用アプリでも、オフ表示→オン操作→同期不可でもオン保持・感嘆符付き雲・状態説明を確認。検証用アプリはCloudKit権限を外した専用保存先を使用し、ユーザーの作品を送信していない。

## 審査提出結果（2026年12月14日）

iOS・Macとも1.6（8）を選択して審査提出し、「1項目が提出されました」と「審査待ち」を確認。変更点は同期設定保持と雲アイコンの状態表示を記載。既存の自動リリース設定を維持。

Macは審査待ちの1.5（7）を取り下げ、1.6（8）へ差し替え。Macの審査メモも同期設定修正の内容に更新。iOSは再ログイン前、Macは再ログイン後に提出完了。
