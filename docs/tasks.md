# TODO・進捗管理

凡例: `[x]` 実際に確認済み / `[ ]` 未完了 / 🔒 ユーザー承認が必要 / 👤 ユーザー操作が必要

## 承認状況

| 事項                      | 状態                                                                                          |
| ------------------------- | --------------------------------------------------------------------------------------------- |
| Q1 Node.js 更新           | 承認（2026-12-02）: Homebrew で Node 24 を導入                                                |
| Q2 リポジトリ公開範囲     | 承認: **Public**                                                                              |
| Q3 レビュワー用アカウント | 承認: `62hb2gjh4c-ctrl`（個人用の 2 つ目のアカウント）                                        |
| Q4 AI レビュー            | 承認: **Codex クラウドのコードレビュー**（ChatGPT Plus 以上を契約済み）。Copilot は契約しない |
| Q5 Cloudflare アカウント  | 作成済み（個人・Free）。Worker 2 つを事前作成、トークンは個別 Worker の Editor                |

## Phase 1：現状確認・要件定義・設計

- [x] 作業ディレクトリ・既存ファイル確認（`dev-workflow-demo/` は空、Git 未初期化）
- [x] CLI 確認（node v22.2.0 / npm 10.9.1 / git 2.39.3 / gh 2.94.0 / docker 27.4、wrangler 未導入）
- [x] 認証確認（gh: ログイン済み、scope = repo, workflow, gist, read:org。**project scope なし**）
- [x] 技術スタック・契約条件の公式情報確認 → requirements.md
- [x] 要件定義書 / システム構成 / ワークフロー / ブランチ戦略 / セキュリティ設計
- [x] 要確認事項 Q1〜Q5 の回答

## Phase 2：ローカル開発環境

- [x] Node.js 24.23.0 を Homebrew で導入（`/opt/homebrew/opt/node@24`。既定の PATH は nodebrew の 22.2 のまま → README 参照）
- [x] Git 初期化（main）、`.gitignore` / `.editorconfig` / `.nvmrc`
- [x] Vite プロジェクト・依存導入（npm 11 の allowScripts で esbuild・workerd のみ許可）
- [x] デモアプリ実装（環境名・version・commit 表示、フォーム検証、`/version.json`、`_headers`）
- [x] README / AGENTS.md / CLAUDE.md（ルールは AGENTS.md に一元化し、CLAUDE.md は `@AGENTS.md` で読み込む）
- [x] ローカル起動確認（vite preview・wrangler dev でトップ 200 / ヘッダ / version.json / 404 を確認、PC・スマホのスクリーンショットを目視）

## Phase 3：品質チェック基盤

- [x] ESLint / Prettier
- [x] Vitest（validation.js、6 件）
- [x] Playwright（表示・主要要素・ボタン・バリデーション・version.json、PC/スマホ 計 8 件）
- [x] ci.yml 作成（actionlint 合格。**GitHub 上での実行は未確認**）
- [x] ローカルで全チェック成功（2026-12-02）

## Phase 4：GitHub 開発基盤

- [x] リポジトリ作成（Public）・main / develop を push（2026-12-02）。https://github.com/Goto-star/dev-workflow-demo 。push 前にコミットのメールを noreply に変更
- [x] develop 作成・デフォルトブランチ化、Rulesets（protect-main / protect-develop）作成。**動作確認（直接 push の拒否など）は未実施**
- [x] Issue / PR テンプレート、CODEOWNERS、ラベル 8 種を作成
- [x] リポジトリ設定（マージ方式・Actions 権限 read・fork PR 承認制・Secret scanning / Push protection・Dependabot）
- [x] Environments 作成（preview / staging=develop のみ / production=main のみ）
- [x] production の承認者設定（`62hb2gjh4c-ctrl` / `Goto-star` / `test-012351`、自己承認可。2026-12-08 に自己承認不可から変更）
- [x] 👤 `gh auth refresh -s project`
- [x] 🔒 Projects 作成（ステータス 5 種）https://github.com/users/Goto-star/projects/1 。Workflows（自動追加・ステータス遷移）は 👤 画面で設定
- [x] 👤 Codex 自動レビュー設定。PR #1 で PR 作成時に自動実行・指摘なしで 👍、承認扱いにならないことを確認
- [x] レビュワー `62hb2gjh4c-ctrl` を Write で招待
- [x] 👤 `62hb2gjh4c-ctrl` で招待を承認
- [x] PR #1: GitHub 上の CI（Quality checks）成功、承認前は `BLOCKED` / `REVIEW_REQUIRED`、承認後 Squash マージ

## Phase 5：Cloudflare 環境

- [x] 👤 Cloudflare アカウント・workers.dev サブドメイン
- [x] 👤 Worker 2 つを事前作成、誤って作成した Git 連携の Worker を削除
- [x] 👤🔒 API トークン発行（STG / 本番、個別 Worker の Editor）・Environment Secrets 登録
- [x] wrangler.jsonc（env.staging / env.production、staging に `previews` ブロック：PR #4）
- [x] 🔒 STG 初回デプロイ（2026-12-02、workflow_dispatch）。`/version.json` の env・commit 一致、CSP / X-Frame-Options、404 を確認
- [x] develop へのマージで STG 自動デプロイ（PR #3〜#5 のマージで 3 回成功）
- [x] Preview: PR #2 で作成 → 疎通確認 → URL コメント、クローズ時に削除（修正: PR #3 エラー表示、#4 previews ブロック、#5 JSON 抽出）
- [ ] 🔒 本番初回デプロイ（リリース PR）

## Phase 6：CI/CD 統合

- [x] GitHub Environments（preview / staging / production）・Environment Secrets
- [x] deploy-staging.yml / deploy-preview.yml（実行確認済み）
- [ ] deploy-production.yml / rollback.yml（作成・actionlint 合格。実行は未確認）
- [ ] デプロイ記録（Job Summary / Deployments / Releases）
- [ ] rollback 用 workflow_dispatch・手順書

## Phase 7：結合検証

- [ ] 正常系（PR → 本番）
- [ ] CI 失敗時のマージ制限
- [ ] AI レビュー表示
- [ ] ブランチ保護（直接 push 拒否）
- [ ] 環境分離
- [ ] 同時デプロイ時の挙動
- [ ] ロールバック
- [ ] セキュリティ確認

## Phase 8：デモ準備・ドキュメント

- [ ] demo-scenario.md、デモ用 Issue
- [ ] github-setup.md / cloudflare-setup.md / deployment.md / rollback.md / review-guidelines.md
- [ ] 未解決事項整理

## 完了条件（要件 §18）

- [x] ローカル環境でアプリケーションが起動する
- [ ] GitHub でソースコードを管理できる
- [ ] PR 作成・更新で CI が実行される
- [ ] テストに失敗するとマージが制限される
- [ ] AI レビューが PR に表示される
- [ ] 人間によるレビュー・承認ができる
- [ ] develop へのマージで STG へ自動反映される
- [ ] リリース PR によって本番リリース対象を管理できる
- [ ] main へのマージで本番へ自動反映される
- [ ] STG と本番を画面上で区別できる
- [ ] デプロイ対象のコミット ID を確認できる
- [ ] デプロイ履歴を確認できる
- [ ] 正常なバージョンにロールバックできる
- [ ] 認証情報が適切に管理されている
- [ ] 構築・運用手順がドキュメント化されている
- [ ] 正常系・異常系のデモを実演できる
