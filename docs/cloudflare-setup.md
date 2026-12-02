# Cloudflare セットアップ手順

> 組織のアカウントは使わず、個人アカウント（Free プラン）を使います。

## 1. 構成

| 項目        | 値                                                                                                                    |
| ----------- | --------------------------------------------------------------------------------------------------------------------- |
| プラン      | Workers Free（静的アセットへのリクエストは無料・無制限）                                                              |
| STG Worker  | `dev-workflow-demo-staging`（`wrangler.jsonc` の `env.staging`）                                                      |
| 本番 Worker | `dev-workflow-demo-production`（`env.production`）                                                                    |
| Preview     | STG Worker 配下の Workers Previews（`pr-<番号>`）。Free は 1 Worker あたり 100 個まで（超えると古いものから自動削除） |
| URL         | `https://<Worker名>.<サブドメイン>.workers.dev`                                                                       |
| デプロイ    | GitHub Actions からのみ。Worker はダッシュボードで事前作成する（2-2）                                                 |

## 2. ユーザーが行う操作

### 2-1. アカウント作成と workers.dev サブドメイン

1. https://dash.cloudflare.com/sign-up で個人アカウントを作成する（Free）
2. 左メニュー **Workers & Pages** を開く。初回はサブドメイン（`<サブドメイン>.workers.dev`）の設定を求められるので決める
   - サブドメインは公開 URL に含まれるため、個人名や所属を連想させない名前を推奨
3. **Account ID** を控える（Workers & Pages の概要画面の右側、またはアカウントのホーム画面で確認できる）

### 2-2. Worker を 2 つ事前に作成する

トークンを特定の Worker に限定する（Editor ロール）と Worker の新規作成ができないため、先に作っておきます。

1. **Workers & Pages** → **作成** → **Hello World から始める**（「Git リポジトリをインポート」は**使わない**）
2. Worker 名 `dev-workflow-demo-staging` でデプロイする
3. 同じ手順で `dev-workflow-demo-production` を作る（中身は初回デプロイで置き換わる）

> Git 連携（Workers Builds）を使うと、GitHub Actions を通らずに Cloudflare が直接デプロイしてしまうため、このデモでは使わない。

### 2-3. API トークンを 2 つ発行する（STG 用・本番用）

2026-09 以降、Workers の権限は「ロール × スコープ」で付与する方式になった（旧 `Workers Scripts` 権限はレガシー）。参考: https://developers.cloudflare.com/workers/authorization/workers/

1. 右上のアイコン → **My Profile** → **API Tokens** → **Create Token** → カスタムトークン
2. 次のように設定する

| 設定項目                       | STG 用                                            | 本番用                                        |
| ------------------------------ | ------------------------------------------------- | --------------------------------------------- |
| トークン名                     | `dev-workflow-demo-staging-gha`                   | `dev-workflow-demo-production-gha`            |
| スコープ                       | 個別の Worker: `dev-workflow-demo-staging`        | 個別の Worker: `dev-workflow-demo-production` |
| ロール                         | Editor                                            | Editor                                        |
| 有効期限                       | 90 日                                             | 90 日                                         |
| クライアント IP フィルタリング | 設定しない（GitHub のランナーは IP が変わるため） | 同左                                          |

3. 作成後に表示されるトークンは一度しか表示されない。**チャットやスクリーンショットに残さず**、次の手順で GitHub に直接登録する

### 2-4. GitHub の Environment Secrets に登録する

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

- [x] 個別 Worker の Editor だけで `wrangler deploy`（静的アセットのアップロードを含む）が成功する（2026-12-02 STG で確認）
- [x] 同じトークンで `wrangler preview` / `preview delete` が成功する（PR #2 で確認）
- [x] Workers Previews はスクリプト無し（静的アセットのみ）の Worker でも動作する。ただし `wrangler.jsonc` の該当 env に `previews` ブロックが必要（無いと `missing a previews block` で失敗）
- [x] STG と本番の Worker・URL が分かれている（STG: `dev-workflow-demo-staging.dev-my-worker.workers.dev`、本番: `dev-workflow-demo-production.dev-my-worker.workers.dev`）
- [ ] 本番トークンでの `wrangler deploy`（初回リリース時に確認）

### 補足：`wrangler preview --json` の出力

成功時も JSON の前に進捗ログが stdout に出る。ワークフローでは行頭が `{` の行以降を JSON として読む（`deploy-preview.yml`）

## 4. トークンのローテーション

1. Cloudflare で新しいトークンを発行する → 2-3 の手順で上書き登録する
2. 次回のデプロイ成功を確認してから、古いトークンを Cloudflare 上で削除する
