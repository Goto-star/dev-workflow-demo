import { expect, test } from '@playwright/test';

test.beforeEach(async ({ page }) => {
  await page.goto('/');
});

test('トップページと主要な要素が表示される', async ({ page }) => {
  await expect(page).toHaveTitle('Development Workflow Demo');
  await expect(page.getByRole('banner')).toBeVisible();
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'このデモで体験できること' })).toBeVisible();
  await expect(page.getByRole('contentinfo')).toBeVisible();
  // 環境名・バージョン・コミットが表示される
  await expect(page.getByTestId('env-name')).toHaveText(/^(local|preview|staging|production)$/);
  await expect(page.getByTestId('version')).toHaveText(/^v\d+\.\d+\.\d+/);
  await expect(page.getByTestId('commit')).not.toBeEmpty();
});

test('ヒーロー画像が代替テキスト付きで表示され、読み込みに成功している', async ({ page }) => {
  const image = page.getByTestId('hero-image');
  await expect(image).toBeVisible();
  await expect(image).toHaveAttribute('alt', /開発ワークフロー/);
  // 画像ファイルが存在しない・壊れている場合は naturalWidth が 0 になる
  await expect
    .poll(() => image.evaluate((img) => img.complete && img.naturalWidth))
    .toBeGreaterThan(0);
});

test('CTA ボタンを押すとフォームの入力欄にフォーカスが移る', async ({ page }) => {
  await page.getByRole('button', { name: 'フォームを試す' }).click();
  await expect(page.getByLabel(/ニックネーム/)).toBeFocused();
});

test('未入力で送信するとエラーが表示され、正しく入力すると完了メッセージが表示される', async ({
  page,
}) => {
  const submit = page.getByRole('button', { name: '入力チェック' });

  await submit.click();
  await expect(page.locator('#nickname-error')).toHaveText('ニックネームを入力してください。');
  await expect(page.locator('#message-error')).toHaveText('メッセージを入力してください。');
  await expect(page.getByLabel(/ニックネーム/)).toHaveAttribute('aria-invalid', 'true');

  await page.getByLabel(/ニックネーム/).fill('<b>テスト</b>');
  await page.getByLabel(/メッセージ/).fill('こんにちは');
  await submit.click();

  await expect(page.locator('#nickname-error')).toBeEmpty();
  // HTML は解釈されず文字列として表示される
  await expect(page.locator('#form-result')).toHaveText(/<b>テスト<\/b> さん、入力チェックOKです/);
  await expect(page.locator('#form-result b')).toHaveCount(0);
});

test('/version.json でビルド情報を取得できる', async ({ request }) => {
  const res = await request.get('/version.json');
  expect(res.ok()).toBe(true);
  const body = await res.json();
  expect(body).toMatchObject({ env: expect.any(String), version: expect.any(String) });
  expect(body.commit).toBeTruthy();
});
