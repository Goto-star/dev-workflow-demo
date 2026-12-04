# リリースフロー（リリース PR の自動作成）

develop → main のリリース PR を常に 1 つ開いておき、develop へのマージごとに自動で更新します。
普段は **Draft（マージ不可）** にしておき、リリースすると決めたときだけ人が「Ready for review」にします。

## 1. 流れ

```mermaid
flowchart TD
    A[feature PR を develop に Squash merge] --> B[STG 自動デプロイ・疎通確認]
    B --> C[Release PR ワークフロー]
    C -->|PR なし| D[Draft のリリース PR を作成]
    C -->|PR あり| E[本文の PR 一覧・バージョンを更新]
    D --> F{リリースする?}
    E --> F
    F -->|まだ| A
    F -->|する| G[version を上げる PR を develop にマージ]
    G --> H[リリース担当が Ready for review<br/>→ CODEOWNERS にレビュー依頼・Slack 通知]
    H --> I[レビュアーが承認 → 人間が Merge commit]
    I --> J[本番デプロイ承認 → デプロイ・疎通確認・Release 作成]
    J --> K[次の develop へのマージで新しい Draft を作成]
```

| 項目           | 内容                                                                                                                                    |
| -------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| 作成・更新     | `.github/workflows/release-pr.yml`（STG デプロイ成功後）→ `scripts/release-pr.sh`                                                       |
| タイトル       | `release: v<develop の package.json の version>`                                                                                        |
| 本文           | 自動生成部分（バージョン、develop の先頭、STG URL、含まれる PR 一覧）＋リリース手順のチェックリスト                                     |
| マージブロック | Draft の間はマージできない。リリース時に人が Ready にする                                                                               |
| Ready 後の更新 | 本文は更新するが **Draft には戻さない**。develop が進むと「新しい push で古い承認を取り消す」により承認が取り消され、再承認が必要になる |
| 人の編集       | `<!-- release-pr:auto:start/end -->` の外側（チェックリスト、メモ）は更新後も保持される                                                 |
| バージョン     | 自動では上げない。リリース前に version を上げる PR を develop にマージする（リリース済みのままだと本文に警告を表示）                    |

## 2. なぜ GitHub App を使うか

| 方法                   | 問題                                                                                                                                                                |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `GITHUB_TOKEN`         | このトークンで作った PR では CI が起動せず、必須チェック `Quality checks` が付かないためマージできない。また、リポジトリ設定で Actions による PR 作成を禁止している |
| 個人のアクセストークン | 有効期限が長く、個人の全権限が漏れるリスクがある                                                                                                                    |
| **GitHub App（採用）** | 実行ごとに 1 時間で失効するトークンを発行。権限を Contents: Read / Pull requests: Write とこのリポジトリに限定できる。App は承認・マージをしない                    |

## 3. セットアップ（ユーザー操作）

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

6. Actions → Release PR → **Run workflow**（develop）で動作確認する

未設定の間、ワークフローは警告を出してスキップします。

## 4. ローカルでの確認・手動実行

```bash
./scripts/release-pr.sh --dry-run   # 作成・更新される本文を表示するだけ（書き込みなし）
```

鍵が漏れた場合は App の設定画面で秘密鍵を削除（Revoke）し、再発行して登録し直します。
