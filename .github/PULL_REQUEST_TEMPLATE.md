## 概要

<!-- 何を・なぜ変更したか。PR タイトルは feat: / fix: / docs: / ci: / chore: で始める -->

Closes #

## 変更内容

-

## 画面確認

<!-- 画面に変更がある場合: Preview URL（bot が自動でコメントします）で確認した内容、スクリーンショット -->

## テスト

- [ ] `npm run check`（lint・format・単体テスト・ビルド）がローカルで通る
- [ ] `npm run test:e2e` がローカルで通る
- [ ] 必要なテストを追加・更新した（不要な場合は理由）

## セルフチェック

- [ ] 入力値を `textContent` 以外で出力していない
- [ ] Secrets・個人情報を含めていない
- [ ] ワークフローを変更した場合、`permissions` の拡大や未固定の Action がない
- [ ] AI レビュー（Codex）の指摘に対応した、または対応しない理由をコメントした

## リリース PR の場合（develop → main）

- [ ] 自動作成されたバージョン更新 PR がある場合は develop にマージした
- [ ] STG で動作確認した（STG のコミット ID: `       `）
- [ ] 含まれる PR / Issue:
- [ ] マージ方式は **Create a merge commit**（Squash しない）
