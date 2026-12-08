# リリースフロー（リリース PR の自動作成と develop フリーズ）

develop → main のリリース PR を常に 1 つ開いておき、develop へのマージごとに自動で積み上げます。
リリース PR は普段 **Draft（マージ不可）** です。リリース担当が **Ready for review** にするとリリース開始となり、
**develop へのマージが止まり（フリーズ）**、リリース PR が承認すればマージできる状態になります。

## 1. 仕様

| #   | 項目               | 仕様                                                                                               |
| --- | ------------------ | -------------------------------------------------------------------------------------------------- |
| 1   | feature → develop  | 承認 1・コードオーナーのレビュー・CI 必須。Squash merge                                            |
| 2   | STG                | develop へのマージごとに自動デプロイ・疎通確認（Deploy Staging）                                   |
| 3   | リリース PR の作成 | develop へのマージ時点で自動作成（なければ Draft で作成、あれば本文を更新）                        |
| 4   | 積み上げ           | リリース PR の中身は develop の先頭。本文の PR 一覧も自動更新                                      |
| 5   | マージブロック     | Draft の間はリリース PR をマージできない。Ready にするとフリーズが始まり、承認があればマージできる |
| 6   | Draft への自動戻し | しない（リリース中止時のみ人が Convert to draft）                                                  |
| 7   | 取り消し           | Revert PR を develop にマージする。本文で取り消された PR を打ち消し線で表示                        |
| 8   | STG の照合         | STG の `/version.json` のコミットと develop の先頭を照合し、本文に ✅ / ⏳ を表示                  |
| 9   | 作成者・権限       | GitHub App（Contents: Read / Pull requests: Write、1 時間で失効）。承認・マージ・Ready 化はしない  |

通常のリリースでは、`develop` のバージョンが `main` と同じか、同じ番号のタグがあると、Release PR ワークフローが次のパッチ番号への更新 PR を作ります（例: `0.1.1` → `0.1.2`）。リリース PR 本文のリンクから差分と CI を確認し、更新 PR を `develop` にマージしてください。STG にそのコミットが反映されたら、リリース PR を Ready にできます。先に Ready にした場合は、Draft に戻してから更新 PR をマージします。

マイナー・メジャーリリースは、希望する未使用の番号を `develop` にマージしてください。自動作成済みのパッチ更新 PR があれば閉じます。

## 2. 状態とマージ可否

| リリース PR の状態                      | develop へのマージ                                                            | リリース PR のマージ |
| --------------------------------------- | ----------------------------------------------------------------------------- | -------------------- |
| Draft（普段）                           | ✅ できる                                                                     | ❌ Draft のため不可  |
| Ready（リリース中）                     | ❌ 必須チェック `Release freeze` が失敗（`release-fix` ラベルの PR のみ通過） | ✅ 承認があれば可    |
| main へマージ / クローズ / Draft に戻す | ✅ 自動で再開（開いている develop 向け PR の `Release freeze` を付け直す）    | —                    |

```mermaid
flowchart TD
    A[feature PR を develop に Squash merge] --> B[STG 自動デプロイ・疎通確認]
    A --> C[Release PR ワークフロー]
    C -->|PR なし| D[Draft のリリース PR を作成]
    C -->|PR あり| E[本文の PR 一覧・STG 照合を更新]
    D --> F{リリースする?}
    E --> F
    F -->|まだ| A
    F -->|する| G[自動作成されたバージョン更新 PR があれば develop にマージ]
    G --> H[STG が ✅ 一致を確認 → Ready for review<br/>= develop フリーズ開始・レビュー依頼・Slack 通知]
    H -->|不具合| I[release-fix ラベルの PR だけ develop にマージ<br/>→ 承認は自動で取り消され再承認]
    I --> H
    H --> J[レビュアーが承認 → 人間が Merge commit]
    J --> K[フリーズ自動解除]
    J --> L[本番デプロイ承認 → デプロイ・疎通確認・Release 作成]
```

## 3. 仕組み

| ファイル                               | 役割                                                                                                                             |
| -------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `.github/workflows/release-pr.yml`     | develop への push・STG デプロイ完了・手動実行で起動し、`scripts/release-pr.sh` を GitHub App のトークンで実行                    |
| `scripts/release-pr.sh`                | リリース PR の作成・本文更新。マーカー `<!-- release-pr:auto:start/end -->` の外側（チェックリスト・メモ）は人の編集を保持       |
| `.github/workflows/release-freeze.yml` | develop 向け PR の更新時はその PR、リリース PR の Ready / Draft 化 / クローズ時は全件について `scripts/release-freeze.sh` を実行 |
| `scripts/release-freeze.sh`            | コミットステータス `Release freeze` を付ける（GITHUB_TOKEN の statuses: write のみ。Secrets 不使用）                             |
| develop の Ruleset                     | 必須チェックに `Release freeze`（GitHub Actions 由来に限定）を追加                                                               |

`scripts/version-bump-pr.sh` は Actions の `GITHUB_TOKEN`（`contents: write`）で `package.json` と `package-lock.json` を 1 コミットにまとめ、`chore/release-v<番号>` ブランチを作成します。PR 作成には既存の GitHub App を使います。同じ番号の更新 PR が開いていれば、そのリンクを再利用します。

### GitHub App を使う理由

| 方法                   | 問題                                                                                                                                          |
| ---------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| `GITHUB_TOKEN`         | このトークンで作った PR では CI が起動せず、必須チェックが付かないためマージできない。リポジトリ設定でも Actions による PR 作成を禁止している |
| 個人のアクセストークン | 有効期限が長く、個人の全権限が漏れるリスクがある                                                                                              |
| **GitHub App（採用）** | 実行ごとに 1 時間で失効するトークン。権限をこのリポジトリの Contents: Read / Pull requests: Write に限定できる                                |

### 制約・既知のリスク

- `Release freeze` は PR 側のワークフロー定義で動くため、PR で release-freeze.yml を書き換えれば判定を変えられる（CI と同じ制約）。`.github/` の変更はコードオーナーのレビューで防ぐ
- フリーズ開始の直前に承認・CI 済みだった PR も、Ready 時の全件付け直しでマージ不可になる。付け直しのワークフローが終わるまでの数十秒間は、すり抜けの余地がある
- fork からの PR はステータスが付かないためマージできない（外部コントリビューションは想定しない）
- Release Freeze は直列実行で、待機中の古い実行は GitHub により破棄される。毎回全件を判定し直すため、最後の実行が最新の状態を反映する（Codex の指摘により対応）
- リリース PR の作成者は App のため、コラボレーター（コードオーナー）であれば誰でも承認できる（開発者本人を含む）。リリース PR の中身は develop で承認・CI 済みの PR だけであり、これを許容する（2026-12-05 決定）。`production` Environment の承認も本人が行えるため（2026-12-08 決定、docs/github-setup.md §5）、リリースの判断からデプロイまで 1 人で進められる。develop に入るコードは全て本人以外が承認済みのため、失うのは「今リリースしてよいか」の 2 人目の確認のみ

## 4. 取り消し（切り戻し）

| 状況                             | 方法                                                                                                                                |
| -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| develop にマージ済み・未リリース | 元の PR の **Revert** ボタンで Revert PR を作り、develop にマージ（フリーズ中は `release-fix` ラベル）。STG・リリース PR に自動反映 |
| 本番にリリース済み               | rollback.yml で直前のバージョンに戻す → 原因の修正または Revert を通常フローでリリース                                              |

develop・main の履歴は書き換えない（force push 禁止）。STG・本番は常にブランチの先頭をデプロイし、疎通確認でコミット SHA を照合する。

## 5. セットアップ（ユーザー操作）

1. https://github.com/settings/apps/new で GitHub App を作成する
   - GitHub App name: 任意（全 GitHub で一意。例: `dev-workflow-demo-release-<任意の文字>`）
   - Homepage URL: このリポジトリの URL
   - Webhook: **Active のチェックを外す**
   - Repository permissions: **Contents: Read-only**、**Pull requests: Read and write**（Metadata: Read-only は自動）。それ以外は No access
   - Where can this GitHub App be installed?: **Only on this account**
2. 作成後の画面で **Client ID** を控え、**Generate a private key** で秘密鍵（.pem）をダウンロードする
3. 左メニュー **Install App** → 自分のアカウント → **Only select repositories** → `dev-workflow-demo`
4. GitHub Settings → Environments で `release-pr` を作成し、Deployment branches and tags を **Selected branches and tags** にして `develop` のみ許可する（**Secret 登録前に必ず制限する**）
5. Client ID（秘密情報ではない）と秘密鍵を Environment に登録し、ダウンロードした .pem を削除する

```bash
gh variable set RELEASE_APP_CLIENT_ID --env release-pr --repo Goto-star/dev-workflow-demo --body "<Client ID>"
gh secret set RELEASE_APP_PRIVATE_KEY --env release-pr --repo Goto-star/dev-workflow-demo < ~/Downloads/<app名>.<日付>.private-key.pem
rm ~/Downloads/<app名>.<日付>.private-key.pem
```

6. develop の Ruleset に必須チェック `Release freeze` を追加する（`scripts/github/ruleset-develop.json`）。その後 Actions → Release Freeze → **Run workflow** で、開いている PR にステータスを付ける
7. Actions → Release PR → **Run workflow**（develop）で動作確認する

App が未設定の間、Release PR ワークフローは警告を出してスキップします。

## 6. ローカルでの確認

```bash
./scripts/release-pr.sh --dry-run                                   # 作成・更新される本文を表示（書き込みなし）
DRY_RUN=1 GH_REPO=Goto-star/dev-workflow-demo ./scripts/release-freeze.sh   # フリーズ判定を表示（書き込みなし）
```

鍵が漏れた場合は App の設定画面で秘密鍵を削除（Revoke）し、再発行して登録し直します。
