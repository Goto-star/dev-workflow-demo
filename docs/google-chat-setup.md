# Google Chat レビュー通知

## 設定（管理者操作）

1. 通知先 Google Chat スペースで受信 Webhook を作成する。
2. GitHub Settings → Environments で `review-notifications` を作成する。
3. Deployment branches and tags を Selected branches and tags に変更し、ブランチ `develop` のみ許可する。タグは許可しない。**Secret 登録前に必ず制限する。**
4. この Environment の Secret に `GOOGLE_CHAT_WEBHOOK_URL` を登録する。Repository Secret には登録しない。

CLI で Secret を登録する場合（URL は対話入力）:

```bash
gh secret set GOOGLE_CHAT_WEBHOOK_URL --env review-notifications --repo Goto-star/dev-workflow-demo
```

## 動作

review_requested → Review Request Event → Google Chat Review Notification。
通知側は develop の定義で実行し、PR のコードや artifact を実行しない。
同一リポジトリの develop/main 向け PR のみ対象。GitHub API から現在のレビュー依頼を取得する。
複数レビュワーの設定や再依頼で通知が複数回送られることがある。通知にはイベント時点の個人ではなく取得時点のレビュワー一覧を表示する。
PR が閉じられた場合、head SHA が変わった場合、依頼が取り消された場合、PR を一意に特定できない場合は通知を省略する。
CI・AI レビュー・Preview の完了は待たない。Google Chat の個人メンションは対象外。
Webhook 未設定時は警告してスキップする。Webhook の失敗は通知ジョブのみ失敗する。

## 確認

マージ後、専用 Environment を設定してから検証用 PR でレビューを依頼する。
Actions で両ワークフローの成功と、Google Chat に PR 番号、タイトル、作成者、レビュワー一覧、URL が届くことを確認する。
再依頼、チームへの依頼、Webhook 未設定、fork PR の除外も確認する。
既存の Quality checks とデプロイ設定は変更しない。
Webhook URL をログ・PR・チャットに貼らない。
