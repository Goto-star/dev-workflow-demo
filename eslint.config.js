import js from '@eslint/js';
import prettier from 'eslint-config-prettier';
import globals from 'globals';

export default [
  { ignores: ['dist/', 'playwright-report/', 'test-results/', '.wrangler/'] },
  js.configs.recommended,
  {
    files: ['src/**/*.js'],
    languageOptions: { globals: globals.browser },
    rules: {
      // XSS 対策: 入力値を HTML として解釈させる API を禁止する
      'no-restricted-properties': [
        'error',
        { property: 'innerHTML', message: 'textContent を使ってください。' },
        { property: 'outerHTML', message: 'textContent を使ってください。' },
        { property: 'insertAdjacentHTML', message: 'DOM API を使ってください。' },
      ],
      'no-restricted-globals': ['error', 'eval'],
    },
  },
  {
    files: ['*.config.js', 'tests/**/*.js', 'scripts/**/*.{js,mjs}'],
    languageOptions: { globals: globals.node },
  },
  prettier,
];
