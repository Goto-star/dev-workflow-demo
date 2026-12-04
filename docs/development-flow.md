# 開発ワークフロー

## 1. 全体フロー

```mermaid
flowchart LR
    A[Issue 作成<br/>Projects: Todo] --> B[feature/* 作成<br/>In Progress]
    B --> C[実装・ローカルテスト<br/>npm run check]
    C --> D[develop 向け PR<br/>In Review]
    D --> E{CI}
    E -->|NG| C
    E -->|OK| F[Preview 確認]
    D --> G[Codex AI レビュー]
    F & G --> H[人間レビュー・承認]
    H --> I[Squash merge → develop<br/>Ready for Release]
    I --> J[STG 自動デプロイ・確認]
    J --> K[Draft のリリース PR を自動更新<br/>リリース時に Ready for review]
    K --> L[CI・承認・Merge commit]
    L --> M[本番デプロイ承認 → 自動デプロイ]
    M --> N[Release 作成・確認<br/>Done]
```

## 2. 手順と責任分担

| #   | 手順                                                                                                                                    | 担当                   | ツール            | Projects ステータス |
| --- | --------------------------------------------------------------------------------------------------------------------------------------- | ---------------------- | ----------------- | ------------------- |
| 1   | Issue 作成（テンプレート使用、ラベル・優先度設定）                                                                                      | 起票者                 | Issues            | Todo                |
| 2   | `develop` から `feature/<issue>-<slug>` 作成                                                                                            | 開発者                 | git               | In Progress         |
| 3   | 実装、`npm run check`（lint/format/unit/build）・`npm run test:e2e`                                                                     | 開発者・AI Agent       | npm               | In Progress         |
| 4   | develop 向け PR 作成（テンプレート、`Closes #N`）                                                                                       | 開発者                 | gh / Web          | In Review           |
| 5   | CI・Codex AI レビュー自動実行                                                                                                           | 自動                   | Actions / Codex   | In Review           |
| 6   | Preview URL で画面確認                                                                                                                  | レビュワー・デザイナー | PR コメント       | In Review           |
| 7   | 人間レビュー・承認（AI 指摘への対応を確認）                                                                                             | レビュワー             | PR                | In Review           |
| 8   | Squash merge                                                                                                                            | 開発者                 | PR                | Ready for Release   |
| 9   | STG 自動デプロイ・疎通確認                                                                                                              | 自動                   | Actions           | Ready for Release   |
| 10  | STG で動作確認                                                                                                                          | 開発者・QA             | ブラウザ          | Ready for Release   |
| 11  | version 更新 PR をマージし、自動作成された Draft のリリース PR を Ready にする（＝develop フリーズ。[リリースフロー](release-flow.md)） | リリース担当           | PR                | Ready for Release   |
| 12  | CI・レビュー・承認                                                                                                                      | レビュワー             | PR                | Ready for Release   |
| 13  | Merge commit で main へ                                                                                                                 | リリース担当           | PR                | —                   |
| 14  | 本番デプロイ承認 → 自動デプロイ・疎通確認・Release 作成                                                                                 | 承認者 / 自動          | Environments      | Done                |
| 15  | 本番確認、Issue クローズ                                                                                                                | リリース担当           | ブラウザ / Issues | Done                |

## 3. AI レビューの位置づけ

- Codex のレビューは**補助**であり、マージ条件の承認数には数えない（Codex は承認者として設定しない）。観点は `AGENTS.md` の「Code Review Rules」と `docs/review-guidelines.md`。
- 指摘は人間が採否を判断し、採用しない場合は理由をコメントで残す。
- AI の結果は確率的で、特定の不具合を必ず検出するとは限らない。品質の最終防衛線は CI と人間レビュー。

## 4. ローカルの品質チェック

| コマンド                                | 内容                                                       |
| --------------------------------------- | ---------------------------------------------------------- |
| `npm run dev`                           | 開発サーバー                                               |
| `npm run lint` / `npm run format:check` | ESLint / Prettier                                          |
| `npm test`                              | Vitest                                                     |
| `npm run build`                         | Vite ビルド                                                |
| `npm run test:e2e`                      | Playwright（ビルド成果物を `vite preview` で配信して実行） |
| `npm run check`                         | lint + format:check + test + build を一括                  |
