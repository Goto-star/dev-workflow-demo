# システム構成 — Development Workflow Demo

## 1. 全体構成

```mermaid
flowchart TD
    Dev[開発者・AI Agent] -->|feature/* push| Repo[(GitHub Repository)]
    Issues[GitHub Issues] --- Projects[GitHub Projects]
    Issues -.Closes #N.-> PR

    Repo --> PR[Pull Request → develop]
    PR --> CI[ci.yml<br/>lint / format / unit / build / e2e]
    PR --> AI[Codex コードレビュー<br/>※補助。承認には数えない]

    CI -->|失敗| Block[マージ不可<br/>Ruleset: required status checks]
    CI -->|成功 workflow_run| PV[deploy-preview.yml]
    PV --> CFPV[Cloudflare Preview<br/>pr-N-dev-workflow-demo-staging.*.workers.dev]
    PV -->|URL コメント| PR

    AI --> Human[人間レビュー・承認]
    CFPV --> Human
    Human -->|Squash merge| Develop[develop]
    Develop --> STGWF[deploy-staging.yml<br/>CI → deploy → smoke]
    STGWF --> STG[Worker: dev-workflow-demo-staging]

    Develop --> RPR[リリース PR develop → main]
    RPR -->|Merge commit| Main[main]
    Main --> PRDWF[deploy-production.yml<br/>CI → 承認 → deploy → smoke → Release]
    PRDWF --> PRD[Worker: dev-workflow-demo-production]
    PRDWF --> Rel[GitHub Release / tag vX.Y.Z]
```

## 2. 環境

| 環境       | 実体                                                                     | URL（予定）                                                | 反映契機        | 承認                                                                          | 環境名表示               |
| ---------- | ------------------------------------------------------------------------ | ---------------------------------------------------------- | --------------- | ----------------------------------------------------------------------------- | ------------------------ |
| Local      | `vite dev` / `wrangler dev`                                              | `http://localhost:5173`                                    | 開発者操作      | —                                                                             | `local`（グレー）        |
| Preview    | STG Worker 配下の **Workers Previews**（`wrangler preview --name pr-N`） | `pr-<N>-dev-workflow-demo-staging.<subdomain>.workers.dev` | PR の CI 成功後 | 不要                                                                          | `preview`（パープル）    |
| Staging    | Worker `dev-workflow-demo-staging`                                       | `dev-workflow-demo-staging.<subdomain>.workers.dev`        | `develop` 更新  | 不要                                                                          | `staging`（オレンジ帯）  |
| Production | Worker `dev-workflow-demo-production`                                    | `dev-workflow-demo-production.<subdomain>.workers.dev`     | `main` 更新     | GitHub Environment `production` の required reviewers（公開リポジトリの場合） | `production`（ネイビー） |

- Preview は**STG 用 Worker に紐づけ**、本番 Worker には一切触れない。Previews は Worker の本番デプロイに影響しない（公式）。
- `wrangler.jsonc` の `env.staging` / `env.production` で Worker 名を分離（`name` + env 名 → `dev-workflow-demo-staging` 等）。
- バックエンドスクリプト無し（`main` 未指定、`assets.directory: ./dist` のみ）。

## 3. ビルドとトレーサビリティ

ビルド時に環境変数を埋め込み、画面と `/version.json` の両方に出力する。

| 変数               | 値の出所                                                                     |
| ------------------ | ---------------------------------------------------------------------------- |
| `VITE_APP_ENV`     | ワークフローが指定（`preview` / `staging` / `production`）。未指定時 `local` |
| `VITE_APP_VERSION` | `package.json` の version                                                    |
| `VITE_COMMIT_SHA`  | `github.sha`（PR の場合は `head_sha`）                                       |
| `VITE_BUILT_AT`    | ビルド時刻                                                                   |

デプロイ後、ワークフローは `curl <URL>/version.json` で `commit` がデプロイ対象 SHA と一致することを確認する（疎通確認＋取り違え検知）。Wrangler の `--message` / `--tag` にも SHA を付与し、Cloudflare 側のデプロイ履歴からも追跡可能にする。

## 4. CI/CD ワークフロー

| ファイル                | トリガー                                                                         | 権限                                                        | Secrets           | 主な処理                                                                                                                                                                                                                |
| ----------------------- | -------------------------------------------------------------------------------- | ----------------------------------------------------------- | ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ci.yml`                | `pull_request`（develop, main）, `workflow_call`                                 | `contents: read`                                            | なし              | npm ci → lint → format:check → unit → build → e2e → `dist` を artifact 化                                                                                                                                               |
| `deploy-preview.yml`    | `workflow_run`（CI 完了・成功・PR 由来・同一リポジトリ）、`pull_request: closed` | `contents: read`, `pull-requests: write`, `actions: read`   | `preview` 環境    | 信頼済みの base ブランチをチェックアウトし Wrangler を用意 → **PR が生成した `dist` artifact のみ**を `wrangler preview` で配置（PR のコードは実行しない） → PR に URL コメント。クローズ時は `wrangler preview delete` |
| `deploy-staging.yml`    | `push: develop`, `workflow_dispatch`                                             | `contents: read`, `deployments: write`                      | `staging` 環境    | CI（reusable）→ develop 最新か確認 → build(staging) → `wrangler deploy --env staging` → smoke                                                                                                                           |
| `deploy-production.yml` | `push: main`, `workflow_dispatch`                                                | `contents: write`（Release 作成のみ）, `deployments: write` | `production` 環境 | CI → 承認待ち → main 最新か確認 → build(production) → `wrangler deploy --env production` → smoke → タグ・GitHub Release 作成                                                                                            |

```mermaid
sequenceDiagram
    autonumber
    participant D as Developer
    participant GH as GitHub
    participant CI as ci.yml (no secrets)
    participant PV as deploy-preview.yml
    participant CF as Cloudflare
    D->>GH: PR作成/更新 (feature → develop)
    GH->>CI: pull_request
    CI->>CI: lint / format / unit / build / e2e
    CI-->>GH: status check + dist artifact
    GH->>PV: workflow_run (success)
    PV->>PV: head repo == this repo ?
    PV->>CF: wrangler preview --name pr-N (dist のみ)
    PV->>GH: PRにPreview URLをコメント
    D->>GH: 承認・Squash merge
    GH->>GH: deploy-staging.yml
    GH->>CF: wrangler deploy --env staging
    GH->>CF: GET /version.json (SHA照合)
```

| `rollback.yml` | `workflow_dispatch`（環境・Version ID・理由を入力） | `contents: read` | 対象環境 | デプロイ履歴を表示 → `wrangler rollback` → `/version.json` を表示 |

- リポジトリのデフォルトブランチは `develop`。`workflow_run` で動く `deploy-preview.yml` はデフォルトブランチ上の定義が使われるため、PR でワークフローを書き換えても Secrets を使う処理は変わらない。
- デプロイ後の疎通確認は `scripts/smoke-test.sh`（トップページ 200 と `/version.json` の env・commit を照合）。

### 競合・古いコミットによる上書きの防止

- `concurrency: { group: deploy-<env>, cancel-in-progress: false }` で環境ごとに直列化。
- デプロイ直前に `git ls-remote origin refs/heads/<branch>` と `github.sha` を比較し、古い場合はスキップ（後続の新しい実行に任せる）。
- Preview は `group: preview-pr-<N>`, `cancel-in-progress: true`（古い Preview は不要）。

## 5. デプロイ履歴・リリース履歴

| 記録先                             | 内容                                                                                             |
| ---------------------------------- | ------------------------------------------------------------------------------------------------ |
| GitHub Deployments（Environments） | `environment:` を指定したジョブが自動記録。リポジトリトップの「Deployments」から環境別履歴を参照 |
| GitHub Actions Job Summary         | 環境・SHA・URL・Wrangler バージョン ID を表形式で出力                                            |
| GitHub Releases                    | 本番デプロイ成功時に `v<version>` タグと自動生成リリースノート                                   |
| Cloudflare                         | `wrangler deployments list --env <env>`（メッセージに SHA）                                      |

## 6. ロールバック方針（詳細は rollback.md で作成予定）

1. **即時復旧**: `wrangler rollback <version-id> --env production`（直近 100 バージョン以内）を `workflow_dispatch` または手動で実行。
2. **恒久対応**: 不具合コミットを `git revert` する PR を作成 → develop → main。再デプロイで不具合が再発しないよう、Git 上のソースとデプロイ状態を一致させる。

## 7. ディレクトリ構成（予定）

参考構成に従う。`public/` は `_headers`（セキュリティヘッダ）配置用。`vitest.config.js` は `vite.config.js` に統合できるため作成しない予定。
