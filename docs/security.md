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

| 項目                  | 方針                                                                                                                                                                                                                             |
| --------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 権限                  | Account › **Workers Scripts: Edit**（公式ガイドのテンプレート「Edit Cloudflare Workers」をベースに不要権限を外す）。追加で必要な権限があれば初回デプロイ時の検証結果で追記                                                       |
| スコープ              | 対象アカウントのみ。ゾーンは不要（workers.dev 利用）                                                                                                                                                                             |
| **Worker 単位の制限** | 公式ドキュメント上、Workers Scripts 権限を**特定の Worker に限定する方法は確認できなかった**（アカウント単位）。したがってトークンを分けても「STG トークンで本番 Worker を更新できない」ことは保証されない                       |
| 分離方法              | それでも **STG 用と本番用でトークンを分けて発行**し、別々の Environment Secrets に格納する（漏えい時の失効範囲を限定・ローテーションを独立化）。本番トークンは `production` Environment（main のみ・承認後）からしか参照できない |
| 完全分離が必要な場合  | Cloudflare アカウントを STG / 本番で分ける（今回は過剰設計として不採用）                                                                                                                                                         |
| 有効期限              | 発行時に有効期限と IP 制限（任意）を設定し、期限をドキュメントに記録                                                                                                                                                             |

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
