# CloudKit 設定と検証

2026-11-05

## 実装

- コンテナ: `iCloud.com.milknuts.smallwriter`
- プライベートDB / custom zone: `SmallWriter`
- レコード: `WriterWork`
- フィールド: `payload` Asset、`revision` String、`deleted` Int64、`formatVersion` Int64（現在1）
- iPhone・iPad・Macは同じBundle ID `com.milknuts.smallwriter`、同じコンテナを使用する。
- XcodeのiCloud capabilityとSmallWriter.entitlementsを設定済み。Push・共有・公開DB・独自サーバーは使わない。
- アプリを開いている間に約60秒ごと、または「今すぐ同期」で実行。初期状態はオフ。
- ローカルSQLiteが正本。保存と送信待ちを同一トランザクションで記録。CloudKitへの成功通知のみで新しい編集の送信待ちを消さない。
- 本文は作品ごとにJSON Assetへ格納し、changeTagを保持したifServerRecordUnchangedで送信。別章の同時編集も競合扱いとなる。
- 競合コピーは別の作品・章・しおりUUIDで保存。受信・コピー作成・トークン更新は全体で成功するか全体で戻る。
- 原稿の削除は本文を持たない削除マーカーを同期する。削除対編集でも本文を独立コピーに保全する。
- iCloudアカウント変更時は停止。別アカウントへの自動アップロード・原稿の自動消去は行わない。
- 日本語変換中、置換・復元・削除の処理中は受信適用を待つ。

## 確認できたこと

- ローカルの保存・バックアップ・復元テストが成功。
- `Tests/SyncChecks.swift`: 2つの独立したDBでオフライン競合、双方の削除対編集、再送、古い送信完了、新しい編集の保持、保存失敗時のコピー・本文・トークン全体のロールバック。
- `Tests/SyncStoreChecks.swift`: 変換中の受信待機、待機中にトークンを進めない、再試行、受信本文の変更通知が不要な再送を生まない、新しい入力は送信待ちになる。
- `Tests/ReplacementStoreChecks.swift`: 従来の置換・取り消し・失敗時保全の回帰確認。
- iOS Simulator UI: 同期設定の初期オフ・案内・手動実行の無効状態、置換・取り消し・再起動のテストが成功。`/tmp/sw-cloud-ui-final.xcresult`
- iOS Simulator、iPhone用、Mac用（署名付き）のビルド成功。Macの開発用デバイス登録とプロビジョニング更新も実施。
- 実際のCloudKit接続: 本番原稿と別の一時保存先・専用設定キーを使った署名済みMac確認アプリで、確認用の原稿を送信。「iCloud同期済み」を確認。
- 次にローカル保存先を空の独立DBへ切り替えて再起動。CloudKitから同じ作品・章・本文を受信したことを実画面で確認。
- 利用者の既存原稿や本番の同期オン・オフ設定は接続確認に使っていない。

## 公開前に残る確認

1. 同じiCloudアカウントのiPhoneとMacで実際の相互編集・再起動を確認する。
2. 両端末をオフラインにして同じ作品を別々に編集し、再接続後に両方の本文が残ることを確認する。削除対編集、章順序・資料・しおりの競合も確認する。
3. 変換中の日本語入力、容量不足・通信失敗・通信中の終了、サインアウト・アカウント切替を実環境で確認する。
4. CloudKit ConsoleでDevelopmentのWriterWorkスキーマ・4フィールドを確認し、本番スキーマへデプロイする。本番データを削除・リセットしない。
5. TestFlight／配布用のProduction環境でiPhoneとMacの同期を確認する。開発環境のデータは本番へ自動移行されない。
6. noteのサポート・プライバシーポリシーに同期の説明を反映する。文案は更新済みだが、noteへの公開は未実施。

この段階で2台の物理端末による同期や本番スキーマの反映まで完了したとは扱わない。同期はバックアップの代わりではない。

## Appleの資料

- [CloudKitのスキーマを本番へ反映する](https://developer.apple.com/documentation/cloudkit/deploying-an-icloud-container-s-schema)
- [比較更新の保存方針](https://developer.apple.com/documentation/cloudkit/ckmodifyrecordsoperation/savepolicy)

接続確認の後処理: 専用原稿の削除マーカーを送信し「iCloud同期済み」を確認。確認アプリ専用の同期設定をオフにして終了した。削除マーカーは再送判定のためCloudKitに保持する。

- 追加保全確認: 自動保存失敗後の受信でも画面の未保存原稿とトークンを保持し、再試行後にローカル・受信両方の本文を残す。アカウント変更通知で同期オフになることをローカルテストで確認（実際のiCloudアカウント切替は未確認）。
