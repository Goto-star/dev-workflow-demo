# セキュリティ設計

## 1. 脅威と対策

| 脅威                                              | 対策                                                                                                                                                                                                                    |
| ------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| API トークンの漏えい                              | ソースに含めない。GitHub **Environment Secrets**（`preview` / `staging` / `production`）に保存。`.env*` は `.gitignore`。ログに出さない（`set -x` 禁止、Secrets は env 経由のみ）                                       |
| 外部 fork PR からの Secrets 窃取                  | `ci.yml` は `pull_request` で Secrets を一切参照しない。Preview デプロイは `workflow_run` で実行し、`head_repository.full_name == github.repository` の場合のみ実行（fork PR は Preview 対象外）                        |
| 権限付きジョブで未信頼コードを実行（pwn request） | `deploy-preview.yml` は **base ブランチ**をチェックアウトし、PR 由来の `dist` artifact（静的ファイル）を配置するだけ。PR の `package.json` スクリプトや `wrangler.jsonc` は使わない。`pull_request_target` は使用しない |
| artifact の改ざん・取り違え                       | artifact は対象 `workflow_run` の run ID 指定で取得。Preview 以外（STG/本番）は自ワークフロー内でビルドし artifact を外部から受け取らない                                                                               |
| 過剰な GITHUB_TOKEN 権限                          | ワークフロー既定 `permissions: {}`、ジョブごとに最小付与（§3）                                                                                                                                                          |
| サプライチェーン（外部 Action）                   | 外部 Action は**コミット SHA で固定**（コメントにタグを併記）。Dependabot（github-actions / npm）で更新 PR を作成。`npm ci` でロックファイル厳守                                                                        |
| 古いコミットによる上書き・同時デプロイ            | 環境別 `concurrency`、デプロイ直前に最新 SHA を確認                                                                                                                                                                     |
| 本番への無承認デプロイ                            | `main` は PR 必須・承認必須。`production` Environment は `main` ブランチのみデプロイ可＋required reviewers（公開リポジトリの場合）                                                                                      |
| XSS（フォーム入力）                               | 入力値は `textContent` でのみ出力、`innerHTML` 禁止（ESLint ルールで検知）。CSP を `_headers` で付与                                                                                                                    |
| 不要な個人情報収集                                | メール・電話等を収集しない。外部送信・保存なし。解析タグなし                                                                                                                                                            |
| Preview URL の公開                                | workers.dev の Preview は公開だが `noindex` が自動付与。機密情報を含まないため許容。必要なら Cloudflare Access で保護                                                                                                   |

## 2. Cloudflare API トークン

| 項目              | 方針                                                                                                                                                                                         |
| ----------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 権限方式          | 2026-09 以降の Workers 細粒度認可（ロール × スコープ）を使う。旧 `Workers Scripts: Edit` はレガシー（廃止日未定、新ロールの Workers 全体 Editor に相当）                                     |
| ロール            | **Editor**（既存 Worker の更新・バージョン・デプロイ・ロールバック）。Worker の作成・削除はできない                                                                                          |
| スコープ          | **個別の Worker**。STG 用は `dev-workflow-demo-staging` のみ、本番用は `dev-workflow-demo-production` のみ。ゾーン権限は不要（workers.dev 利用）                                             |
| Worker の事前作成 | Editor は Worker を作成できない（作成には Workers 全体の Admin が必要）ため、2 つの Worker はダッシュボードで事前作成する（Hello World、Git 連携なし）                                       |
| 分離              | STG トークンでは本番 Worker を更新できない。STG 用は `staging` / `preview`、本番用は `production` の Environment Secrets のみに格納。本番トークンは main・承認後のジョブからしか参照できない |
| Preview           | `wrangler preview` が STG Worker の Editor で動くかは公式に記載がなく、初回 PR で検証する                                                                                                    |
| 有効期限          | 90 日。IP 制限は設定しない（GitHub ホストランナーの IP は固定できない）                                                                                                                      |
| 参考              | https://developers.cloudflare.com/workers/authorization/workers/                                                                                                                             |

## 3. GitHub Actions 権限

| ワークフロー          | permissions                                                                            |
| --------------------- | -------------------------------------------------------------------------------------- |
| ci.yml                | `contents: read`                                                                       |
| deploy-preview.yml    | `contents: read`, `actions: read`（artifact 取得）, `pull-requests: write`（コメント） |
| deploy-staging.yml    | `contents: read`, `deployments: write`                                                 |
| deploy-production.yml | `contents: write`（タグ・Release 作成ジョブのみ）, `deployments: write`                |

## 4. GitHub リポジトリ設定

- Secret scanning / Push protection 有効（公開リポジトリは無料）
- Dependabot alerts / security updates 有効
- Actions: 「Fork pull request workflows from outside collaborators」= **Require approval for all external contributors**
- Actions: Workflow permissions = **Read repository contents**（既定を read-only に）、「Allow GitHub Actions to create and approve pull requests」= 無効
