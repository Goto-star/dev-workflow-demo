import { describe, expect, it } from 'vitest';
import { LIMITS, validateForm } from '../../src/validation.js';

describe('validateForm', () => {
  it('正しい入力は valid になり、前後の空白は除去される', () => {
    const result = validateForm({ nickname: '  たろう ', message: ' こんにちは ' });
    expect(result.valid).toBe(true);
    expect(result.errors).toEqual({});
    expect(result.values).toEqual({ nickname: 'たろう', message: 'こんにちは' });
  });

  it('未入力・空白のみはエラーになる', () => {
    const result = validateForm({ nickname: '   ', message: '' });
    expect(result.valid).toBe(false);
    expect(result.errors.nickname).toBe('ニックネームを入力してください。');
    expect(result.errors.message).toBe('メッセージを入力してください。');
  });

  it('上限文字数ちょうどは OK、超えるとエラーになる', () => {
    expect(validateForm({ nickname: 'a'.repeat(LIMITS.nicknameMax), message: 'x' }).valid).toBe(
      true,
    );
    const over = validateForm({
      nickname: 'a'.repeat(LIMITS.nicknameMax + 1),
      message: 'b'.repeat(LIMITS.messageMax + 1),
    });
    expect(over.errors.nickname).toContain('20文字以内');
    expect(over.errors.message).toContain('200文字以内');
  });

  it('絵文字などのサロゲートペアも 1 文字として数える', () => {
    const result = validateForm({ nickname: '😀'.repeat(LIMITS.nicknameMax), message: 'ok' });
    expect(result.valid).toBe(true);
  });

  it('制御文字を含む入力はエラーになる', () => {
    const result = validateForm({ nickname: 'abc\u0000', message: 'ok' });
    expect(result.errors.nickname).toBe('ニックネームに使用できない文字が含まれています。');
  });

  it('HTML を含む入力も文字列として扱い、検証自体は通す（出力側で textContent を使う）', () => {
    const result = validateForm({ nickname: '<b>bold</b>', message: '<script>x</script>' });
    expect(result.valid).toBe(true);
    expect(result.values.nickname).toBe('<b>bold</b>');
  });
});
