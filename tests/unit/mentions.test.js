import { describe, expect, it } from 'vitest';
import {
  EXCERPT_MAX,
  buildMentionMessage,
  escapeText,
  excerpt,
  extractMentions,
  isTrustedAssociation,
  parseRunTitle,
} from '../../scripts/lib/mentions.js';

describe('extractMentions', () => {
  it('本文中のメンションを重複なし（大文字小文字を区別しない）で取り出す', () => {
    expect(extractMentions('@alice 確認お願いします。@bob-2, @Alice')).toEqual(['alice', 'bob-2']);
  });

  it('メールアドレス・パッケージ名・@@ は対象外', () => {
    expect(extractMentions('a@example.com @types/node @@carol x@dave')).toEqual([]);
  });

  it('コードブロック・インラインコード・引用行のメンションは無視する', () => {
    const body = ['```js', '// @alice', '```', '`@bob`', '> @carol', '@dave'].join('\n');
    expect(extractMentions(body)).toEqual(['dave']);
  });

  it('インデントのコードブロック（空行の後の 4 スペース・タブ）は無視し、リストの続きは対象にする', () => {
    expect(extractMentions('前文\n\n    @alice\n\n\t@bob\n本文 @carol')).toEqual(['carol']);
    expect(extractMentions('- 項目\n    @dave')).toEqual(['dave']);
  });

  it('Slack 形式の <@U123> は対象外', () => {
    expect(extractMentions('<@U123ABC> @alice')).toEqual(['alice']);
  });

  it('閉じていないコードブロックは末尾まで無視する', () => {
    expect(extractMentions('@alice\n```\n@bob')).toEqual(['alice']);
  });

  it('ユーザー名は 39 文字ちょうどまで。超過・末尾ハイフン・連続ハイフンは対象外', () => {
    const max = 'a'.repeat(39);
    expect(extractMentions(`@${max}`)).toEqual([max]);
    expect(extractMentions(`@${'a'.repeat(40)}`)).toEqual([]);
    expect(extractMentions('@bad- @ba--d')).toEqual([]);
  });

  it('句読点の直前で終わるメンションは取り出す', () => {
    expect(extractMentions('(@alice) @bob。@carol.')).toEqual(['alice', 'bob', 'carol']);
  });

  it('空・null・空白のみは空配列', () => {
    expect(extractMentions('')).toEqual([]);
    expect(extractMentions(null)).toEqual([]);
    expect(extractMentions('   ')).toEqual([]);
  });
});

describe('isTrustedAssociation', () => {
  it('OWNER / MEMBER / COLLABORATOR のみ許可する', () => {
    expect(['OWNER', 'MEMBER', 'COLLABORATOR'].every(isTrustedAssociation)).toBe(true);
    expect(['CONTRIBUTOR', 'FIRST_TIMER', 'NONE', undefined].some(isTrustedAssociation)).toBe(
      false,
    );
  });
});

describe('parseRunTitle', () => {
  it('受け口の run-name から種類・PR 番号・ID を取り出す', () => {
    expect(parseRunTitle('mention review 37 123')).toEqual({ kind: 'review', pr: 37, id: '123' });
    expect(parseRunTitle('mention review_comment 1 99')).toEqual({
      kind: 'review_comment',
      pr: 1,
      id: '99',
    });
  });

  it('形式が違う・数値以外・0 始まりは null', () => {
    for (const title of [
      '',
      undefined,
      'mention issue 1 2',
      'mention review 1',
      'mention review 1 2 3',
      'mention review 01 2',
      'mention review 1 x',
      'mention review 1 2; curl',
    ]) {
      expect(parseRunTitle(title)).toBeNull();
    }
  });
});

describe('excerpt / escapeText', () => {
  it('空白を詰め、上限ちょうどはそのまま、超過は切り詰める', () => {
    expect(excerpt(' a\n\n b ')).toBe('a b');
    expect(excerpt('あ'.repeat(EXCERPT_MAX))).toBe('あ'.repeat(EXCERPT_MAX));
    expect(excerpt('あ'.repeat(EXCERPT_MAX + 1))).toBe(`${'あ'.repeat(EXCERPT_MAX)}…`);
  });

  it('& < > をエスケープする', () => {
    expect(escapeText('<!channel> & <https://evil|x>')).toBe(
      '&lt;!channel&gt; &amp; &lt;https://evil|x&gt;',
    );
  });
});

describe('buildMentionMessage', () => {
  const input = {
    type: 'pr',
    number: 37,
    title: 'feat: <b>',
    url: 'https://github.com/o/r/pull/37#issuecomment-1',
    author: 'alice',
    mentions: ['bob', 'carol'],
    body: '@bob 見てください <!here>',
  };

  it('リンク・タイトル・メンション先・抜粋を含むメッセージを作る', () => {
    expect(buildMentionMessage(input).text).toBe(
      [
        ':speech_balloon: メンション',
        '<https://github.com/o/r/pull/37#issuecomment-1|PR #37>: feat: &lt;b&gt;',
        '@bob, @carol（投稿者: alice）',
        '> @bob 見てください &lt;!here&gt;',
      ].join('\n'),
    );
  });

  it('Issue は Issue と表示し、本文が空なら引用を付けない', () => {
    const text = buildMentionMessage({ ...input, type: 'issue', body: '' }).text;
    expect(text).toContain('|Issue #37>');
    expect(text).not.toContain('\n>');
  });

  it('GitHub 以外の URL や | を含む URL は拒否する', () => {
    expect(() => buildMentionMessage({ ...input, url: 'https://evil.example/x' })).toThrow();
    expect(() => buildMentionMessage({ ...input, url: 'https://github.com/x|y' })).toThrow();
  });
});
