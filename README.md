# Development Workflow Demo

GitHub を中心とした開発ワークフロー（Issue → PR → CI / AI レビュー → Preview → STG → リリース PR → 本番 → ロールバック）を実演するためのデモリポジトリです。アプリは 1 ページの静的サイトで、Cloudflare Workers Static Assets に配置します。

> 個人の検証用プロジェクトです。特定の組織のコード・データ・認証情報・インフラは含みません。

## 環境

| 環境       | URL                   | 反映契機                |
| ---------- | --------------------- | ----------------------- |
| Local      | http://localhost:5173 | `npm run dev`           |
| Preview    | PR に bot がコメント  | PR の CI 成功後         |
| Staging    | 設定後に記載          | `develop` 更新時        |
| Production | 設定後に記載          | `main` 更新時（承認後） |

画面上部の帯に、環境名・バージョン・コミット ID が表示されます。`/version.json` でも確認できます。

## はじめかた

必要なもの: Node.js 24（`.nvmrc`。最低 22.12）、npm

```bash
npm ci
npm run dev                         # 開発サーバー
npm run check                       # lint・format・単体テスト・ビルド
npx playwright install chromium     # 初回のみ
npm run test:e2e                    # E2E テスト
```

## 技術構成

HTML / CSS / JavaScript、Vite、Vitest、Playwright、ESLint、Prettier、GitHub Actions、Cloudflare Workers（Wrangler）。バックエンドとデータベースは使いません。

## ワークフロー

| ファイル                                  | 内容                                                                            |
| ----------------------------------------- | ------------------------------------------------------------------------------- |
| `.github/workflows/ci.yml`                | PR ごとに lint・format・単体テスト・ビルド・E2E を実行                          |
| `.github/workflows/deploy-preview.yml`    | CI 成功後に PR 用の Preview を作成し、URL を PR にコメント。PR クローズ時に削除 |
| `.github/workflows/deploy-staging.yml`    | develop 更新時に STG へデプロイし、疎通を確認                                   |
| `.github/workflows/deploy-production.yml` | main 更新時に、承認を経て本番へデプロイし、GitHub Release を作成                |
| `.github/workflows/rollback.yml`          | Cloudflare 上の過去バージョンへ手動でロールバック                               |

## Slack レビュー通知

レビュー依頼時に Slack へ通知できます。設定と動作確認は [Slack セットアップ](docs/slack-setup.md) を参照してください。

## ドキュメント

| ドキュメント                                        | 内容                                     |
| --------------------------------------------------- | ---------------------------------------- |
| [requirements.md](docs/requirements.md)             | 要件、技術選定、費用・契約条件           |
| [architecture.md](docs/architecture.md)             | システム構成、環境、CI/CD                |
| [development-flow.md](docs/development-flow.md)     | 開発の流れ                               |
| [release-flow.md](docs/release-flow.md)             | リリースフロー（リリース PR の自動作成） |
| [branching-strategy.md](docs/branching-strategy.md) | ブランチ戦略、マージ方式、hotfix         |
| [github-setup.md](docs/github-setup.md)             | GitHub の設定手順                        |
| [cloudflare-setup.md](docs/cloudflare-setup.md)     | Cloudflare の設定手順                    |
| [images.md](docs/images.md)                         | 画像の追加・差し替え手順                 |
| [review-guidelines.md](docs/review-guidelines.md)   | レビューガイドライン                     |
| [security.md](docs/security.md)                     | セキュリティ設計                         |
| [tasks.md](docs/tasks.md)                           | TODO・進捗                               |

開発ルールは [AGENTS.md](AGENTS.md) にまとめています（AI エージェントと人間で共通）。
