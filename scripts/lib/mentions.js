// メンション通知の純粋関数（GitHub API・Webhook には触れない）。
// 通知先は { text } 形式で組み立てる。リンクの <url|text> は Slack と Google Chat の両方で使える。

// GitHub のユーザー名: 英数字とハイフン（先頭・末尾・連続ハイフン不可）、最大 39 文字。
// 直前が英数字・記号（メールアドレス、@@、Slack の <@U123> など）、
// 直後が英数字・ハイフン・スラッシュ（@types/node など）なら対象外。
const MENTION = /(?<![\w`./@<-])@([a-z\d](?:[a-z\d]|-(?=[a-z\d])){0,38})(?![\w/-])/gi;

/** 空行の後に続く、4 スペース以上またはタブで始まる行（Markdown のインデントコードブロック）を除く */
function stripIndentedCode(text) {
  let prevBlank = true;
  let inCode = false;
  return text
    .split('\n')
    .map((line) => {
      const indented = /^(?: {4}|\t)/.test(line) && line.trim() !== '';
      inCode = indented && (inCode || prevBlank);
      prevBlank = line.trim() === '';
      return inCode ? '' : line;
    })
    .join('\n');
}

const TRUSTED_ASSOCIATIONS = new Set(['OWNER', 'MEMBER', 'COLLABORATOR']);

export const MAX_MENTIONS = 10;
export const EXCERPT_MAX = 200;

/** コードブロック・インラインコード・引用行を除いた本文から、重複なしでユーザー名を取り出す */
export function extractMentions(body) {
  if (typeof body !== 'string' || body === '') return [];
  const text = stripIndentedCode(body)
    .replace(/^ {0,3}(`{3,}|~{3,})[^\n]*\n[\s\S]*?(?:^ {0,3}\1[^\n]*$|(?![\s\S]))/gm, ' ')
    .replace(/`[^`\n]*`/g, ' ')
    .replace(/^ {0,3}>.*$/gm, ' ');
  const seen = new Set();
  const logins = [];
  for (const [, login] of text.matchAll(MENTION)) {
    const key = login.toLowerCase();
    if (!seen.has(key)) {
      seen.add(key);
      logins.push(login);
    }
  }
  return logins;
}

/** 投稿者がリポジトリの関係者か（外部からの投稿で通知を乱発させない） */
export function isTrustedAssociation(association) {
  return TRUSTED_ASSOCIATIONS.has(association);
}

/**
 * 受け口ワークフローの run-name（"mention review 37 123"）から対象を取り出す。
 * 形式が違えば null。値は数値のみ受け付ける。
 */
export function parseRunTitle(title) {
  const match = /^mention (review|review_comment) ([1-9]\d{0,9}) ([1-9]\d{0,19})$/.exec(
    String(title ?? '').trim(),
  );
  if (!match) return null;
  return { kind: match[1], pr: Number(match[2]), id: match[3] };
}

/** Slack の mrkdwn で特別な意味を持つ & < > をエスケープする（リンク・メンションの偽装防止） */
export function escapeText(text) {
  return String(text ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

/** 空白を詰めて先頭 max 文字（コードポイント単位）に切り詰める */
export function excerpt(text, max = EXCERPT_MAX) {
  const chars = [
    ...String(text ?? '')
      .replace(/\s+/g, ' ')
      .trim(),
  ];
  return chars.length > max ? `${chars.slice(0, max).join('')}…` : chars.join('');
}

/** GitHub 上のページ URL だけをリンクにする（| や > でリンク表記を壊させない） */
export function isSafeGitHubUrl(url) {
  return typeof url === 'string' && /^https:\/\/github\.com\/[^\s|<>]+$/.test(url);
}

/**
 * 通知メッセージを組み立てる。
 * @param {{ type: 'issue' | 'pr', number: number, title: string, url: string,
 *           author: string, mentions: string[], body: string }} input
 */
export function buildMentionMessage({ type, number, title, url, author, mentions, body }) {
  if (!isSafeGitHubUrl(url)) throw new Error('Unexpected URL');
  const label = type === 'pr' ? 'PR' : 'Issue';
  const names = mentions.map((login) => `@${escapeText(login)}`).join(', ');
  const lines = [
    ':speech_balloon: メンション',
    `<${url}|${label} #${number}>: ${escapeText(title)}`,
    `${names}（投稿者: ${escapeText(author)}）`,
  ];
  const quote = excerpt(body);
  if (quote) lines.push(`> ${escapeText(quote)}`);
  return { text: lines.join('\n') };
}
