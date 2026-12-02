import { readFileSync } from 'node:fs';
import { defineConfig } from 'vite';

// ビルド情報はワークフローから環境変数で渡す（未指定時はローカル用の値）
//   APP_ENV     : local | preview | staging | production
//   COMMIT_SHA  : デプロイ対象のコミット SHA（40 桁）
const pkg = JSON.parse(readFileSync(new URL('./package.json', import.meta.url), 'utf8'));

const ALLOWED_ENVS = ['local', 'preview', 'staging', 'production'];
const appEnv = process.env.APP_ENV || 'local';
if (!ALLOWED_ENVS.includes(appEnv)) {
  throw new Error(`APP_ENV must be one of ${ALLOWED_ENVS.join(', ')} (got "${appEnv}")`);
}

const buildInfo = {
  env: appEnv,
  version: pkg.version,
  commit: process.env.COMMIT_SHA || 'local',
  builtAt: new Date().toISOString(),
};

const repoUrl =
  process.env.GITHUB_SERVER_URL && process.env.GITHUB_REPOSITORY
    ? `${process.env.GITHUB_SERVER_URL}/${process.env.GITHUB_REPOSITORY}`
    : '';

/** /version.json を出力し、デプロイ後の疎通確認・コミット照合に使う */
function versionJson() {
  return {
    name: 'version-json',
    generateBundle() {
      this.emitFile({
        type: 'asset',
        fileName: 'version.json',
        source: `${JSON.stringify(buildInfo, null, 2)}\n`,
      });
    },
  };
}

export default defineConfig({
  define: {
    'import.meta.env.VITE_APP_ENV': JSON.stringify(buildInfo.env),
    'import.meta.env.VITE_APP_VERSION': JSON.stringify(buildInfo.version),
    'import.meta.env.VITE_COMMIT_SHA': JSON.stringify(buildInfo.commit),
    'import.meta.env.VITE_REPO_URL': JSON.stringify(repoUrl),
  },
  plugins: [versionJson()],
  build: {
    sourcemap: false,
  },
  test: {
    include: ['tests/unit/**/*.test.js'],
    environment: 'node',
  },
});
