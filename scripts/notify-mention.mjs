// メンション通知（.github/workflows/notify-mention-slack.yml から実行）。
// 本文は GitHub のイベント・API から取得し直し、PR のコードは実行しない。
// 環境変数: GITHUB_EVENT_NAME, GITHUB_EVENT_PATH, GITHUB_REPOSITORY, GH_TOKEN,
//           RUN_TITLE（workflow_run のみ）, WEBHOOK_URL（未設定ならスキップ）, DRY_RUN=1（送信せず表示）
import { readFileSync } from 'node:fs';
import {
  MAX_MENTIONS,
  buildMentionMessage,
  extractMentions,
  isTrustedAssociation,
  parseRunTitle,
} from './lib/mentions.js';

const env = process.env;
const API = env.GITHUB_API_URL || 'https://api.github.com';
const REPO = env.GITHUB_REPOSITORY;

async function github(path, { allow404 = false } = {}) {
  const res = await fetch(`${API}/repos/${REPO}${path}`, {
    headers: {
      Accept: 'application/vnd.github+json',
      Authorization: `Bearer ${env.GH_TOKEN}`,
      'X-GitHub-Api-Version': '2022-11-28',
    },
  });
  if (allow404 && res.status === 404) return null;
  if (!res.ok) throw new Error(`GitHub API ${path} failed: ${res.status}`);
  return res.status === 204 ? {} : res.json();
}

/** イベントから通知対象（本文・投稿者・リンク先）を取り出す。対象外なら null */
async function resolveSource() {
  const event = JSON.parse(readFileSync(env.GITHUB_EVENT_PATH, 'utf8'));

  if (env.GITHUB_EVENT_NAME === 'issues') {
    const { issue } = event;
    return {
      type: 'issue',
      number: issue.number,
      title: issue.title,
      url: issue.html_url,
      user: issue.user,
      association: issue.author_association,
      body: issue.body,
    };
  }

  if (env.GITHUB_EVENT_NAME === 'issue_comment') {
    const { issue, comment } = event;
    return {
      type: issue.pull_request ? 'pr' : 'issue',
      number: issue.number,
      title: issue.title,
      url: comment.html_url,
      user: comment.user,
      association: comment.author_association,
      body: comment.body,
    };
  }

  if (env.GITHUB_EVENT_NAME === 'workflow_run') {
    const target = parseRunTitle(env.RUN_TITLE);
    if (!target) return null;
    const pr = await github(`/pulls/${target.pr}`, { allow404: true });
    if (pr?.head?.repo?.full_name !== REPO) return null;
    const item =
      target.kind === 'review'
        ? await github(`/pulls/${target.pr}/reviews/${target.id}`, { allow404: true })
        : await github(`/pulls/comments/${target.id}`, { allow404: true });
    if (!item) return null;
    // 別 PR のコメント ID を渡されても通知しない
    if (!item.pull_request_url?.endsWith(`/pulls/${target.pr}`)) return null;
    return {
      type: 'pr',
      number: pr.number,
      title: pr.title,
      url: item.html_url,
      user: item.user,
      association: item.author_association,
      body: item.body,
    };
  }

  return null;
}

async function main() {
  const source = await resolveSource();
  if (!source) return console.log('No notification target; skipping.');
  if (source.user?.type === 'Bot') return console.log('Posted by a bot; skipping.');
  if (!isTrustedAssociation(source.association)) {
    return console.log('Author is not a repository member; skipping.');
  }

  const author = source.user.login;
  const candidates = extractMentions(source.body)
    .filter((login) => login.toLowerCase() !== author.toLowerCase())
    .slice(0, MAX_MENTIONS);
  const mentions = [];
  for (const login of candidates) {
    // 担当者に指定できるユーザー＝個人リポジトリではオーナーとコラボレーター。
    // /collaborators/{user} は push 権限が必要で、読み取り専用の GITHUB_TOKEN では使えない
    if (await github(`/assignees/${encodeURIComponent(login)}`, { allow404: true })) {
      mentions.push(login);
    }
  }
  if (mentions.length === 0) return console.log('No collaborator mentioned; skipping.');

  const payload = buildMentionMessage({ ...source, author, mentions });
  if (env.DRY_RUN === '1') return console.log(JSON.stringify(payload, null, 2));

  if (!env.WEBHOOK_URL) return console.log('::warning::SLACK_WEBHOOK_URL is not configured');
  if (!env.WEBHOOK_URL.startsWith('https://hooks.slack.com/services/')) {
    throw new Error('Invalid Slack webhook URL');
  }
  const res = await fetch(env.WEBHOOK_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
    signal: AbortSignal.timeout(30_000),
  });
  // レスポンス本文や URL はログに出さない
  if (!res.ok) throw new Error(`Slack notification failed: ${res.status}`);
  console.log(`Slack notification sent (${mentions.length} mention(s)).`);
}

main().catch((error) => {
  console.error(`::error::${error.message}`);
  process.exit(1);
});
