# GitHub セットアップ手順

`gh` CLI で再現できる手順です。`OWNER=Goto-star`、`REPO=dev-workflow-demo` として読み替えてください。

## 1. 方針

| 項目               | 設定                                         | 理由                                                                               |
| ------------------ | -------------------------------------------- | ---------------------------------------------------------------------------------- |
| 公開範囲           | Public                                       | GitHub Free で Rulesets と Environments の承認者機能を使うため                     |
| デフォルトブランチ | `develop`                                    | PR の向き先を既定で develop にする。workflow_run（Preview）は develop の定義で動く |
| マージ方式         | Squash と Merge commit を許可、Rebase は無効 | docs/branching-strategy.md                                                         |
| レビュワー         | 個人用の 2 つ目のアカウント                  | GitHub では自分の PR を自分で承認できない                                          |
| AI レビュー        | Codex のクラウドコードレビュー               | docs/requirements.md §7                                                            |

## 2. リポジトリ作成（Claude Code が承認後に実行）

```bash
gh repo create $OWNER/$REPO --public --source . --remote origin --push
git switch -c develop && git push -u origin develop
gh repo edit $OWNER/$REPO --default-branch develop \
  --enable-squash-merge --enable-merge-commit --enable-rebase-merge=false \
  --delete-branch-on-merge --enable-auto-merge=false
# Squash 時のコミットメッセージを PR タイトル・本文にする
gh api -X PATCH repos/$OWNER/$REPO -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY \
  -f merge_commit_title=PR_TITLE -f merge_commit_message=PR_BODY
```

## 3. Actions とセキュリティの設定

```bash
# GITHUB_TOKEN の既定を読み取り専用に。Actions に PR の作成・承認をさせない
gh api -X PUT repos/$OWNER/$REPO/actions/permissions/workflow \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false
# 外部コントリビューターの fork PR のワークフローは毎回承認を必須に
gh api -X PUT repos/$OWNER/$REPO/actions/permissions/fork-pr-contributor-approval \
  -f approval_policy=all_external_contributors
# Secret scanning / Push protection / Dependabot
gh api -X PATCH repos/$OWNER/$REPO --input - <<'EOF'
{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}
EOF
gh api -X PUT repos/$OWNER/$REPO/vulnerability-alerts
gh api -X PUT repos/$OWNER/$REPO/automated-security-fixes
```

## 4. Rulesets

`main` と `develop` にそれぞれ設定します。違いは許可するマージ方式だけです。

| ルール                           | main              | develop                            |
| -------------------------------- | ----------------- | ---------------------------------- |
| ブランチの削除を禁止             | ✅                | ✅                                 |
| force push を禁止                | ✅                | ✅                                 |
| PR 必須                          | ✅                | ✅                                 |
| 承認数                           | 1                 | 1                                  |
| 新しい push で古い承認を取り消す | ✅                | ✅                                 |
| 最後の push を自分以外が承認する | ❌（※）           | ✅                                 |
| 未解決の会話があるとマージ不可   | ✅                | ✅                                 |
| 必須ステータスチェック           | `Quality checks`  | `Quality checks`, `Release freeze` |
| 許可するマージ方式               | Merge commit のみ | Squash, Merge commit               |
| Bypass                           | なし              | なし                               |
| コードオーナーのレビュー必須     | ✅                | ✅                                 |

※ main では「最後の push を自分以外が承認する」を無効にしている。リリース PR（develop → main）の先頭は develop の最新コミットで、develop へのマージを行った人が「push した人」とみなされる。レビュアーが develop の PR をマージすると、そのレビュアーはリリース PR を承認できず、作成者も自分の PR を承認できないため、マージできなくなる（PR #9 で発生）。develop に入るコミットは全て PR・承認・CI を通過済みのため、main 側でこの条件を外しても未レビューのコードは入らない。hotfix ブランチ（保護なし）では、レビュアーが自分で push して自分で承認できる点が残るリスクとなるため、hotfix は「作成者が push・レビュアーは承認のみ」を運用ルールとする。`production` Environment は自己承認を許可しているため（§5 ※2）、このルールを破ると 1 人で未レビューのコードを本番へ出せる。仕組みでは防げず、運用ルールに依存する。

```bash
gh api -X POST repos/$OWNER/$REPO/rulesets --input scripts/github/ruleset-main.json
gh api -X POST repos/$OWNER/$REPO/rulesets --input scripts/github/ruleset-develop.json
```

既存の Ruleset を変更するときは、JSON で丸ごと上書きせず、現在の設定を読み込んで差分だけ加える（GitHub が後から追加した設定項目を消さないため）。例: develop に必須チェックを追加する

```bash
gh api repos/$OWNER/$REPO/rulesets/<ID> \
  | jq '{name,target,enforcement,conditions,bypass_actors,rules:[.rules[] | if .type=="required_status_checks" then .parameters.required_status_checks += [{"context":"Release freeze","integration_id":15368}] else . end]}' \
  | gh api -X PUT repos/$OWNER/$REPO/rulesets/<ID> --input -
```

変更後は `scripts/github/ruleset-*.json` も同じ内容に更新する。

- 必須チェック `Quality checks` は ci.yml の集約ジョブ名（ESLint / Prettier / Unit / Build / E2E の全ジョブ成功で成功）。ジョブを増減しても Ruleset は変更不要。`integration_id: 15368` は GitHub Actions を表し、他のアプリが同名のチェックを報告してもマージ条件を満たせないようにする
- develop の必須チェック `Release freeze` は release-freeze.yml が付けるコミットステータス。リリース PR が Ready の間は失敗し、develop へのマージを止める（`release-fix` ラベルの PR は例外）。詳細は docs/release-flow.md
- CODEOWNERS にレビュワー用アカウントを含めているため、コードオーナーのレビュー必須を有効にしている。CODEOWNERS のユーザーは Write 権限が必要（招待の承認前は無効）

## 5. Environments

| Environment            | デプロイできるブランチ | 承認者                                                                                                                                     | Secrets                                                                     |
| ---------------------- | ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------- |
| `preview`              | 制限なし（※）          | なし                                                                                                                                       | STG 用トークン、Account ID                                                  |
| `staging`              | `develop`              | なし                                                                                                                                       | STG 用トークン、Account ID                                                  |
| `production`           | `main`                 | コラボレーター全員（`62hb2gjh4c-ctrl` / `Goto-star` / `test-012351`）。自己承認可（※2）。招待の承認後に設定（承認前は API がエラーになる） | 本番用トークン、Account ID                                                  |
| `release-pr`           | `develop`              | なし                                                                                                                                       | リリース PR 用 GitHub App の秘密鍵（変数: Client ID）。docs/release-flow.md |
| `review-notifications` | `develop`              | なし                                                                                                                                       | Slack Webhook URL。docs/slack-setup.md                                      |

※ Preview の削除ジョブは `pull_request`（closed）イベントで動き、ref が `refs/pull/<番号>/merge` になるため、ブランチ制限をかけられません。fork PR は除外し、PR のコードを実行しない設計で守ります。

リポジトリ変数（Secrets ではない値）: `STAGING_URL`、`PRODUCTION_URL`

※2 `production` の承認は「本番へ出すタイミングの確認」と位置付け、デプロイを起動した本人（main へマージした人）も承認できる（Prevent self-review 無効、2026-12-08 決定）。コードの妥当性は develop / main への PR で本人以外が承認済みのため、本番デプロイで 2 人目の確認を重ねない。残るリスクは hotfix（§4 の※）。

## 6. ラベル

`type: feature` / `type: bug` / `type: docs` / `type: ci` / `priority: P0` / `priority: P1` / `priority: P2` / `release` / `release-fix`（リリース中のフリーズを通過させる不具合修正）

## 7. Projects（ユーザー操作が必要）

1. `gh` に Projects の権限を追加する: `! gh auth refresh -s project`
2. Claude Code が Project を作成し、Status を `Todo / In Progress / In Review / Ready for Release / Done` に設定する
3. Project の **Workflows**（画面右上 … → Workflows）で次を有効にする（API では設定できない）

| Workflow                     | 設定                                                                  |
| ---------------------------- | --------------------------------------------------------------------- |
| Auto-add to project          | このリポジトリの Issue と PR を自動で追加                             |
| Item added to project        | Status = Todo                                                         |
| Pull request linked to issue | Status = In Review                                                    |
| Item closed                  | Status = Ready for Release（develop へのマージで Issue が閉じるため） |

本番リリース後、リリース PR に含まれる Issue を Done に移します。

## 8. Codex のコードレビュー（ユーザー操作が必要）

1. https://chatgpt.com/codex で GitHub アカウントを接続し、このリポジトリへのアクセスを許可する
2. https://chatgpt.com/settings/code-review でリポジトリを選び、**Automatic review** を ON にする
3. PR を作成して Codex のレビューが付くことを確認する。付かない場合は `@codex review` とコメントする

## 9. レビュワー用アカウント（ユーザー操作が必要）

1. 個人用の 2 つ目の GitHub アカウントを用意する（他人のアカウントは使わない）
2. Claude Code がコラボレーター（Write 権限）として招待する → 2 つ目のアカウントで招待を承認する
3. CODEOWNERS と `production` Environment の承認者に追加する
