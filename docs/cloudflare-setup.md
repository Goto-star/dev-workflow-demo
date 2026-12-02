# Cloudflare セットアップ手順

> 勤務先の Cloudflare アカウントは使わず、個人アカウント（Free プラン）を使います。

## 1. 構成

| 項目        | 値                                                                                                                    |
| ----------- | --------------------------------------------------------------------------------------------------------------------- |
| プラン      | Workers Free（静的アセットへのリクエストは無料・無制限）                                                              |
| STG Worker  | `dev-workflow-demo-staging`（`wrangler.jsonc` の `env.staging`）                                                      |
| 本番 Worker | `dev-workflow-demo-production`（`env.production`）                                                                    |
| Preview     | STG Worker 配下の Workers Previews（`pr-<番号>`）。Free は 1 Worker あたり 100 個まで（超えると古いものから自動削除） |
| URL         | `https://<Worker名>.<サブドメイン>.workers.dev`                                                                       |
| デプロイ    | GitHub Actions からのみ。Worker は初回デプロイ時に自動作成される                                                      |

## 2. ユーザーが行う操作

### 2-1. アカウント作成と workers.dev サブドメイン

1. https://dash.cloudflare.com/sign-up で個人アカウントを作成する（Free）
2. 左メニュー **Workers & Pages** を開く。初回はサブドメイン（`<サブドメイン>.workers.dev`）の設定を求められるので決める
   - サブドメインは公開 URL に含まれるため、個人名や勤務先を連想させない名前を推奨
3. **Account ID** を控える（Workers & Pages の概要画面の右側、またはアカウントのホーム画面で確認できる）

### 2-2. API トークンを 2 つ発行する（STG 用・本番用）

1. 右上のアイコン → **My Profile** → **API Tokens** → **Create Token**
2. **Custom token** の **Get started** を選ぶ
3. 次のように設定する

| 設定項目                    | STG 用                                            | 本番用                             |
| --------------------------- | ------------------------------------------------- | ---------------------------------- |
| Token name                  | `dev-workflow-demo-staging-gha`                   | `dev-workflow-demo-production-gha` |
| Permissions                 | Account ／ **Workers Scripts** ／ **Edit**        | 同左                               |
| Account Resources           | Include ／ 自分のアカウント                       | 同左                               |
| Zone Resources              | 設定不要（独自ドメインを使わない）                | 同左                               |
| Client IP Address Filtering | 設定しない（GitHub のランナーは IP が変わるため） | 同左                               |
| TTL                         | 例: 3 か月後の日付                                | 同左                               |

4. **Continue to summary** → **Create Token**。表示されたトークンは一度しか表示されない
5. **トークンをチャットに貼らないでください。** 次の手順で GitHub に直接登録します

> 注意: 公式ドキュメント上、Workers Scripts の権限を特定の Worker に限定する方法は確認できませんでした。STG 用トークンでも技術的には本番 Worker を更新できます。トークンを分けるのは、漏えい時に失効させる範囲を限定し、本番トークンを `production` Environment（main ブランチ・承認後）からしか使えないようにするためです。

### 2-3. GitHub の Environment Secrets に登録する

リポジトリ作成と Environments 作成（docs/github-setup.md）の後に、Claude Code のプロンプトで `!` を付けて実行します。トークンは入力プロンプトに貼り付けるため、ログやチャットに残りません。

```bash
! gh secret set CLOUDFLARE_API_TOKEN --env staging    --repo Goto-star/dev-workflow-demo
! gh secret set CLOUDFLARE_API_TOKEN --env preview    --repo Goto-star/dev-workflow-demo   # STG 用と同じトークン
! gh secret set CLOUDFLARE_API_TOKEN --env production --repo Goto-star/dev-workflow-demo   # 本番用トークン
! gh secret set CLOUDFLARE_ACCOUNT_ID --env staging    --repo Goto-star/dev-workflow-demo
! gh secret set CLOUDFLARE_ACCOUNT_ID --env preview    --repo Goto-star/dev-workflow-demo
! gh secret set CLOUDFLARE_ACCOUNT_ID --env production --repo Goto-star/dev-workflow-demo
```

## 3. 確認項目（初回デプロイ時に検証する）

- [ ] `Workers Scripts: Edit` だけで `wrangler deploy` が成功するか（追加の権限が必要なら本書に追記する）
- [ ] 同じトークンで `wrangler preview` / `preview delete` が成功するか
- [ ] Workers Previews がスクリプト無し（静的アセットのみ）の Worker で動作するか
- [ ] STG と本番の Worker が別々に作成され、URL が分かれているか

## 4. トークンのローテーション

1. Cloudflare で新しいトークンを発行する → 2-3 の手順で上書き登録する
2. 次回のデプロイ成功を確認してから、古いトークンを Cloudflare 上で削除する
