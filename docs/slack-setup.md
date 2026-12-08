# Slack レビュー通知

次のとき、Slack のチャンネルへ通知します（Incoming Webhook を使用。Slack の無料プランで利用可）。

- PR でレビューを依頼したとき
- PR のコメント・Issue の本文・コメントでコラボレーターがメンションされたとき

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

## 動作（レビュー依頼）

review_requested → Review Request Event → Slack Review Notification。

- 通知側は workflow_run で develop の定義で実行し、PR のコードや artifact を実行しない。Secrets を使うのは通知側だけ。
- 同一リポジトリの develop/main 向け PR のみ対象。GitHub API から現在のレビュー依頼を取得する。
- 通知内容: PR 番号（リンク）、タイトル、作成者、取得時点のレビュワー一覧。
- PR タイトル等の `& < >` はエスケープする（`<!channel>` などのメンションやリンクの偽装を防ぐ）。
- 複数レビュワーの設定や再依頼で通知が複数回送られることがある。
- PR が閉じられた場合、head SHA が変わった場合、依頼が取り消された場合、PR を一意に特定できない場合は通知を省略する。
- CI・AI レビュー・Preview の完了は待たない。Slack の個人メンションは対象外。
- Webhook 未設定時は警告してスキップする。Webhook の失敗は通知ジョブのみ失敗する（マージ条件には影響しない）。

## 動作（メンション）

| メンションの場所                    | 経路                                                                        |
| ----------------------------------- | --------------------------------------------------------------------------- |
| Issue の本文（作成時）              | issues → Slack Mention Notification                                         |
| Issue・PR の会話コメント            | issue_comment → Slack Mention Notification                                  |
| PR のレビュー本文・行ごとのコメント | pull_request_review(\_comment) → Mention Event → Slack Mention Notification |

- Slack Mention Notification は develop の定義・develop のチェックアウトで動き、PR のコードは実行しない（issues / issue_comment / workflow_run はいずれもデフォルトブランチで動くイベント）。
- PR のレビュー・行コメントは PR 側の定義で動くため、Secrets を持たない Mention Event を受け口にする。渡すのは run-name に入れた PR 番号とコメント ID（数値）だけで、本文は通知側が GitHub API から取得し直す。指定の PR に属さない ID は無視する。
- 投稿者が OWNER / MEMBER / COLLABORATOR の場合だけ通知する（外部からのコメントで通知を乱発させない）。issues / issue_comment ではジョブの起動条件でも判定する。Bot の投稿は対象外。
- workflow_run は、起動元が `.github/workflows/mention-event.yml` の pull_request_review(\_comment) イベントの場合だけ受け付ける（同名の別ワークフローからの起動を防ぐ）。
- メンション先はコラボレーターに限る（`@types/node` のような表記や部外者は除外）。投稿者自身へのメンション、コードブロック・インラインコード・引用行（`>`）の中のメンションは無視する。1 件あたり最大 10 人。
- 通知内容: リンク（Issue / PR 番号）、タイトル、メンション先、投稿者、本文の先頭 200 文字。`& < >` はエスケープする。
- Slack 側では個人メンションにならない（チャンネルへの投稿のみ）。
- 本文・コメントの編集、Issue 本文以外の PR 本文は対象外。
- Mention Event は PR 側の定義で動くため、このワークフローの導入前に作られたブランチの PR では、develop を取り込むまでレビュー本文・行コメントのメンションは通知されない。
- コラボレーターかどうかは `GET /repos/{owner}/{repo}/assignees/{user}`（担当者に指定できるか）で判定する。`/collaborators/{user}` は push 権限が必要で、読み取り専用の `GITHUB_TOKEN` では使えないため。
- 判定ロジックは `scripts/lib/mentions.js`（単体テスト `tests/unit/mentions.test.js`）、実行は `scripts/notify-mention.mjs`。送信せず内容だけ確認するには `DRY_RUN=1` を付けて実行する。
- メッセージは `{ "text": ... }` 形式で、リンクは `<url|text>` 表記。Google Chat の Webhook も同じ形式を受け付けるため、移行時は送信先の URL チェックとシークレットの差し替えで対応できる見込み（未検証）。

## 確認

1. 専用 Environment と Secret を設定する。
2. 検証用 PR でレビュワーを指定する。
3. Actions で両ワークフローの成功と、Slack に通知が届くことを確認する。
4. メンション: develop へのマージ後、Issue と PR にコラボレーターをメンションしたコメント・レビューコメントを書き、Slack Mention Notification の成功と通知を確認する（issues / issue_comment は develop にマージされるまで動かない）。

Webhook URL をログ・PR・チャットに貼らない。漏れた場合は Slack アプリの Incoming Webhooks 画面で該当 Webhook を削除（Revoke）し、作り直す。
