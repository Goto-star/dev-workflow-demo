import './style.css';
import { validateForm } from './validation.js';

// ビルド時に vite.config.js で埋め込まれるビルド情報
const build = {
  env: import.meta.env.VITE_APP_ENV || 'local',
  version: import.meta.env.VITE_APP_VERSION || '0.0.0',
  commit: import.meta.env.VITE_COMMIT_SHA || 'local',
  repoUrl: import.meta.env.VITE_REPO_URL || '',
};

function renderBuildInfo() {
  document.documentElement.dataset.env = build.env;

  for (const el of document.querySelectorAll('[data-build="env"]')) {
    el.textContent = build.env;
  }
  for (const el of document.querySelectorAll('[data-build="version"]')) {
    el.textContent = `v${build.version}`;
  }

  const shortSha = build.commit.slice(0, 7);
  for (const el of document.querySelectorAll('[data-build="commit"]')) {
    if (build.repoUrl && /^[0-9a-f]{40}$/.test(build.commit)) {
      const link = document.createElement('a');
      link.href = `${build.repoUrl}/commit/${build.commit}`;
      link.textContent = shortSha;
      link.rel = 'noopener';
      el.replaceChildren(link);
    } else {
      el.textContent = shortSha;
    }
  }
}

function setupCta() {
  const cta = document.querySelector('#cta-button');
  const nickname = document.querySelector('#nickname');
  cta?.addEventListener('click', () => {
    document.querySelector('#contact')?.scrollIntoView({ behavior: 'smooth' });
    nickname?.focus({ preventScroll: true });
  });
}

function setupForm() {
  const form = document.querySelector('#demo-form');
  const result = document.querySelector('#form-result');
  if (!form || !result) return;

  form.addEventListener('submit', (event) => {
    event.preventDefault();
    const data = new FormData(form);
    const { valid, errors, values } = validateForm({
      nickname: data.get('nickname'),
      message: data.get('message'),
    });

    for (const name of ['nickname', 'message']) {
      const input = form.elements.namedItem(name);
      const errorEl = document.querySelector(`#${name}-error`);
      const error = errors[name] ?? '';
      input.setAttribute('aria-invalid', String(Boolean(error)));
      errorEl.textContent = error;
    }

    if (!valid) {
      result.textContent = '';
      result.dataset.state = 'error';
      form.querySelector('[aria-invalid="true"]')?.focus();
      return;
    }

    // 入力値は textContent でのみ出力する（innerHTML は使わない）
    result.textContent = `${values.nickname} さん、入力チェックOKです。（デモのため送信・保存はされません）`;
    result.dataset.state = 'success';
    form.reset();
  });
}

renderBuildInfo();
setupCta();
setupForm();

// [DEMO] CI 失敗確認用（マージしない）: 未使用変数で ESLint を失敗させる
const unusedDemoValue = 1;
