import { defineConfig } from 'e2e';
import { mobile } from '@e2e-dev/mobile';

// Pilot: deterministic steps only, no agent/model calls (no cost).
// CI builds ios/build/.../STUDIOCHERIE.app and installs it on the booted
// simulator before `e2e run`; the engine only opens the pinned bundleId.
export default defineConfig({
  targets: [
    {
      name: 'ios',
      engine: mobile({ platform: 'ios' }),
      app: {
        bundleId: 'app.rork.xhozd938ie79zdqd5plem',
        permissions: { photos: 'grant', camera: 'grant' },
      },
    },
  ],
  tests: ['tests/**/*.e2e.ts'],
  workers: 1,
  timeout: 180_000,
});
