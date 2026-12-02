# AGENTS.md

このファイルは人間の開発者と AI エージェント（Codex、Claude Code など）が共通で従う開発ルールです。
`CLAUDE.md` はこのファイルを読み込むだけにし、**ルールはここに一元管理する**（内容の食い違いを防ぐため）。

## プロジェクト概要

- 1 ページの静的サイト（HTML / CSS / JavaScript、Vite でビルド）
- ホスティング: Cloudflare Workers Static Assets（Worker スクリプト無し）
- バックエンド・DB・外部 API は使わない。依存パッケージを増やさない
- 目的はアプリ機能ではなく、開発ワークフロー（PR・CI/CD・レビュー）のデモ

## コマンド

| 目的             | コマンド                                                         |
| ---------------- | ---------------------------------------------------------------- |
| 依存インストール | `npm ci`（Node は `.nvmrc` のバージョン）                        |
| 開発サーバー     | `npm run dev`                                                    |
| まとめてチェック | `npm run check`（lint・format・単体テスト・ビルド）              |
| E2E              | `npm run test:e2e`（初回のみ `npx playwright install chromium`） |
| フォーマット修正 | `npm run format`                                                 |

PR を出す前に `npm run check` と `npm run test:e2e` が通ることを確認する。

## ブランチと PR

- `develop` から `feature/<issue番号>-<概要>` または `fix/<issue番号>-<概要>` を作り、`develop` へ PR を出す
- 緊急修正のみ `main` から `hotfix/<概要>` を作る（手順: `docs/branching-strategy.md`）
- `main` / `develop` へ直接 push しない。force push・履歴の書き換えをしない
- PR タイトルは `feat:` / `fix:` / `docs:` / `ci:` / `chore:` で始める。本文に `Closes #<issue>` を書く
- 1 PR は 1 つの目的に絞る

## コーディング規約

- 入力値を画面に出すときは `textContent` を使う。`innerHTML` / `outerHTML` / `insertAdjacentHTML` / `eval` は使わない（ESLint で禁止）
- 外部 CDN・外部フォント・解析タグを追加しない（CSP で `'self'` のみ許可している）
- 個人情報（メールアドレス・電話番号など）を集める入力欄を追加しない
- ロジックは `src/validation.js` のような純粋関数に分け、`tests/unit/` に単体テストを書く
- 画面の振る舞いを変えたら `tests/e2e/` を更新する。テストは必要十分な数にとどめる

## セキュリティ

- API トークン・Secrets をコード・ログ・PR 本文に書かない。`.env*` / `.dev.vars*` はコミットしない
- ワークフローの `permissions` は最小限にし、外部 Action はコミット SHA で固定する（タグをコメントで併記）
- `pull_request_target` を使わない。Secrets を使うジョブで PR のコードを実行しない
- デプロイは GitHub Actions からのみ行う。ローカルから STG・本番へ `wrangler deploy` しない

## Code Review Rules

AI レビュー（Codex）と人間のレビューで共通の観点。詳細は `docs/review-guidelines.md`。

### 重大度

- P0（マージ不可）: セキュリティ上の欠陥、本番障害につながるバグ、Secrets の露出、CI/CD の権限昇格
- P1（原則修正）: 機能の不具合、テスト不足で回帰を検出できない変更、アクセシビリティの重大な欠落

### 必ず確認すること

- 入力値が `textContent` 以外で DOM に出力されていないか（XSS）
- `src/validation.js` の変更に対応する単体テストがあり、境界値（上限ちょうど・超過・空白のみ）を確認しているか
- `.github/workflows/` の変更で、`permissions` の拡大、未固定の外部 Action、`pull_request_target`、Secrets を使うジョブでの PR コード実行、Secrets のログ出力が起きていないか
- `wrangler.jsonc` の変更で、STG と本番の Worker 名・環境の分離が崩れていないか
- フォームの label・`aria-invalid`・`aria-live` が保たれているか
- 環境名・バージョン・コミット ID の表示や `/version.json` を壊していないか（デプロイ後の疎通確認に使う）
