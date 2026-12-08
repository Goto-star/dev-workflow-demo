# ブランチ戦略・マージ方式

## 1. ブランチ

| ブランチ                 | 用途       | 作成元    | マージ先                      | 保護                                                      |
| ------------------------ | ---------- | --------- | ----------------------------- | --------------------------------------------------------- |
| `main`                   | 本番       | —         | —                             | Ruleset（PR 必須・承認 1・CI 必須・削除/force push 禁止） |
| `develop`                | STG        | `main`    | `main`（リリース PR）         | 同上                                                      |
| `feature/<issue>-<slug>` | 機能開発   | `develop` | `develop`                     | なし                                                      |
| `fix/<issue>-<slug>`     | 不具合修正 | `develop` | `develop`                     | なし                                                      |
| `hotfix/<slug>`          | 緊急修正   | `main`    | `main` → 同期 PR で `develop` | なし                                                      |

## 2. マージ方式

| PR                            | 方式                      | 理由                                                                                                                                                                                                                                         |
| ----------------------------- | ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| feature/fix → develop         | **Squash merge**          | 1 PR = 1 コミットで develop の履歴を読みやすくする。PR タイトルを Conventional Commits 形式にし、リリースノートの材料にする                                                                                                                  |
| develop → main（リリース PR） | **Create a merge commit** | develop のコミットをそのまま main に取り込むため、main と develop の共通祖先が更新され、次回以降のリリース PR に過去の変更が再出現しない。**Squash すると main 側に別 SHA の同内容コミットが生まれ、毎回コンフリクトや差分の重複が発生する** |
| hotfix → main                 | Create a merge commit     | 同上                                                                                                                                                                                                                                         |
| main → develop（同期 PR）     | Create a merge commit     | hotfix とリリースのマージコミットを develop に戻す                                                                                                                                                                                           |

- リポジトリ設定: Squash と Merge commit を許可、Rebase merge は無効。
- Ruleset の「Allowed merge methods」で `develop`=Squash+Merge、`main`=Merge のみに制限。
- `main` には「Require linear history」を**付けない**（マージコミットを使うため）。

```mermaid
gitGraph
    commit id: "init"
    branch develop
    checkout develop
    branch feature/12-new-button
    commit id: "add button"
    commit id: "fix style"
    checkout develop
    merge feature/12-new-button id: "feat: #12 (squash)" type: HIGHLIGHT
    checkout main
    merge develop id: "Release v0.2.0" tag: "v0.2.0"
    branch hotfix/form-crash
    commit id: "fix crash"
    checkout main
    merge hotfix/form-crash id: "Hotfix v0.2.1" tag: "v0.2.1"
    checkout develop
    merge main id: "sync main → develop"
```

## 3. 繰り返しリリース時の履歴

マージコミット方式では main にだけ「Release マージコミット」が積まれ、develop は「main より N コミット遅れ」と表示される。**内容（ツリー）の差は無い**ため実害はないが、表示を揃えたい場合や hotfix があった場合は、リリース後に `main → develop` の同期 PR を作る。同期 PR のマージコミットは次回リリースで main に入るが、内容差分は空なので収束する。

## 4. hotfix 手順

1. `git switch main && git pull && git switch -c hotfix/<slug>`
2. 修正・テスト、`package.json` のパッチバージョンを上げる
3. `hotfix/<slug> → main` の PR（CI・承認）→ Merge commit → 本番自動デプロイ
4. 直ちに `main → develop` の同期 PR を作成し Merge commit でマージ（develop 側で同じ箇所を変更していればここでコンフリクト解消）
5. STG に自動反映されたことを確認

> 同期 PR 用に作業ブランチを切る場合: `git switch -c sync/main-to-develop origin/main` → PR base を develop に。

## 5. コミット・PR 規約

- PR タイトル: `feat: …` / `fix: …` / `docs: …` / `ci: …` / `chore: …`
- PR 本文に `Closes #<issue>`（develop への squash でも Issue と PR が紐づく。※Issue の自動クローズはデフォルトブランチへのマージ時のみ動作するため、Projects 上のステータス管理と併用する）
- バージョン: SemVer。通常は自動作成されたパッチ更新 PR を `develop` にマージする（[リリースフロー](release-flow.md)）
