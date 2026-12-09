import { defineConfig } from 'e2e';
import { mobile } from '@e2e-dev/mobile';
import { limrun } from '@e2e-dev/limrun';

// Pilot: deterministic steps only, no agent/model calls (no cost).
// CI builds STUDIOCHERIE.app on a Limrun remote Mac (lim xcode build),
// downloads the uploaded asset as cherie-app.zip, and @e2e-dev/limrun
// installs it on a hosted iOS simulator per worker.
export default defineConfig({
  targets: [
    {
      name: 'ios',
      engine: mobile({ platform: 'ios', device: limrun() }),
      app: {
        bundleId: 'app.rork.xhozd938ie79zdqd5plem',
        appPath: 'cherie-app.tar.gz',
        permissions: { photos: 'grant', camera: 'grant' },
      },
    },
  ],
  tests: ['tests/**/*.e2e.ts'],
  workers: 1,
  timeout: 180_000,
});
