# Slack レビュー通知

PR でレビューを依頼したとき、Slack のチャンネルへ通知します（Incoming Webhook を使用。Slack の無料プランで利用可）。

## 設定（ユーザー操作）

1. 個人用の Slack ワークスペースと通知用チャンネル（例: `#dev-notifications`）を用意する。勤務先のワークスペースは使わない。
2. https://api.slack.com/apps → **Create New App** → **From scratch** でアプリを作成し、ワークスペースを選ぶ。
3. 左メニュー **Incoming Webhooks** → **On** → **Add New Webhook to Workspace** → 通知先チャンネルを選んで許可する。
4. 表示された `https://hooks.slack.com/services/...` をコピーする（チャット・PR・Issue に貼らない）。
5. GitHub Settings → Environments で `review-notifications` を作成する。
6. Deployment branches and tags を **Selected branches and tags** に変更し、ブランチ `develop` のみ許可する。タグは許可しない。**Secret 登録前に必ず制限する。**
7. この Environment の Secret に `SLACK_WEBHOOK_URL` を登録する。Repository Secret には登録しない。

```bash
# URL は対話入力（画面・履歴に残らない）
gh secret set SLACK_WEBHOOK_URL --env review-notifications --repo Goto-star/dev-workflow-demo
```

## 動作

review_requested → Review Request Event → Slack Review Notification。

- 通知側は workflow_run で develop の定義で実行し、PR のコードや artifact を実行しない。Secrets を使うのは通知側だけ。
- 同一リポジトリの develop/main 向け PR のみ対象。GitHub API から現在のレビュー依頼を取得する。
- 通知内容: PR 番号（リンク）、タイトル、作成者、取得時点のレビュワー一覧。
- PR タイトル等の `& < >` はエスケープする（`<!channel>` などのメンションやリンクの偽装を防ぐ）。
- 複数レビュワーの設定や再依頼で通知が複数回送られることがある。
- PR が閉じられた場合、head SHA が変わった場合、依頼が取り消された場合、PR を一意に特定できない場合は通知を省略する。
- CI・AI レビュー・Preview の完了は待たない。Slack の個人メンションは対象外。
- Webhook 未設定時は警告してスキップする。Webhook の失敗は通知ジョブのみ失敗する（マージ条件には影響しない）。

## 確認

1. 専用 Environment と Secret を設定する。
2. 検証用 PR でレビュワーを指定する。
3. Actions で両ワークフローの成功と、Slack に通知が届くことを確認する。

Webhook URL をログ・PR・チャットに貼らない。漏れた場合は Slack アプリの Incoming Webhooks 画面で該当 Webhook を削除（Revoke）し、作り直す。
