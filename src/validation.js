// フォーム入力チェック（デモ用）。外部送信・保存は行わない。
// 純粋関数として実装し、単体テストの対象にする。

export const LIMITS = Object.freeze({
  nicknameMax: 20,
  messageMax: 200,
});

// 制御文字（改行・タブ以外）は受け付けない
// eslint-disable-next-line no-control-regex
const CONTROL_CHARS = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/;

/**
 * @param {{ nickname?: string, message?: string }} input
 * @returns {{ valid: boolean, errors: Record<string, string>, values: { nickname: string, message: string } }}
 */
export function validateForm(input) {
  const nickname = String(input?.nickname ?? '').trim();
  const message = String(input?.message ?? '').trim();
  const errors = {};

  if (nickname === '') {
    errors.nickname = 'ニックネームを入力してください。';
  } else if ([...nickname].length > LIMITS.nicknameMax) {
    errors.nickname = `ニックネームは${LIMITS.nicknameMax}文字以内で入力してください。`;
  } else if (CONTROL_CHARS.test(nickname)) {
    errors.nickname = 'ニックネームに使用できない文字が含まれています。';
  }

  if (message === '' && nickname === '') {
    errors.message = 'メッセージを入力してください。';
  } else if ([...message].length > LIMITS.messageMax) {
    errors.message = `メッセージは${LIMITS.messageMax}文字以内で入力してください。`;
  } else if (CONTROL_CHARS.test(message)) {
    errors.message = 'メッセージに使用できない文字が含まれています。';
  }

  return { valid: Object.keys(errors).length === 0, errors, values: { nickname, message } };
}
