import { test, expect } from 'e2e';
import { execFileSync } from 'node:child_process';

// Limrun-hosted devices start with an empty photo library. Push the fixture
// photo onto the provider-created instance before the picker test runs.
function ensureLimrunPhoto() {
  if (!process.env.LIMRUN_API_KEY) return;
  const list = JSON.parse(execFileSync('lim', ['ios', 'list', '--json']).toString());
  const ready = list.filter((i: any) => i.status?.state === 'ready');
  if (!ready.length) throw new Error('no ready Limrun iOS instance found');
  const id = ready[ready.length - 1].metadata.name.split('/').pop();
  const pushed = JSON.parse(
    execFileSync('lim', ['ios', 'push-file', 'tests/fixtures/shirt.jpg', 'shirt.jpg', '--id', id, '--json']).toString(),
  );
  execFileSync('lim', ['ios', 'simctl', '--id', id, 'addmedia', 'booted', pushed.remotePath]);
}

// Port of .maestro/items.yaml (the most brittle Maestro flow: it used three
// percentage-based taps). Deterministic locators only: no agent steps, no
// model calls. The photo cell in the system picker is matched by its
// accessibility name ("Photo, <EXIF date>"), per e2e's mobile docs.

async function tapWhileVisible(screen: any, role: string, name: string, max = 6) {
  for (let i = 0; i < max; i++) {
    const visible = await screen.getByRole(role, name).isVisible().catch(() => false);
    if (!visible) return;
    await screen.getByRole(role, name).tap();
  }
}

async function swipeUpUntilVisible(screen: any, role: string, name: string, max = 4) {
  for (let i = 0; i < max; i++) {
    const visible = await screen.getByRole(role, name).isVisible().catch(() => false);
    if (visible) return;
    await screen.swipe({ direction: 'up' });
  }
}

test('closet: add item with photo, wear count, edit', { platforms: ['ios'] }, async ({ app, screen, device }) => {
  ensureLimrunPhoto();
  await app.open();

  // Onboarding (same path as the Maestro flow).
  await tapWhileVisible(screen, 'button', 'つづける');
  await screen.getByRole('button', 'はじめる').tap();
  await screen.getByPlaceholder('例：ちえ').fill('テスト');
  await screen.getByRole('button', 'クローゼットを開く').tap();
  await tapWhileVisible(screen, 'button', 'Allow');
  await expect(screen.getByTestId('closet-add-button')).toBeVisible();

  // Add an item (was: tapOn point "87%,81%").
  await screen.getByTestId('closet-add-button').tap();
  await expect(screen.getByText('新しいアイテム')).toBeVisible();

  // Pick a photo from the library (tests/fixtures/shirt.jpg, injected above).
  await screen.getByText('撮影・写真を選ぶ').tap();
  await screen.getByRole('button', '写真から選ぶ').tap();
  await screen.getByRole('image', /^Photo, /).first().tap();

  // Background removal can fail on the simulator; close the error if shown.
  const photoError = await screen.getByText('写真を登録できません').isVisible().catch(() => false);
  if (photoError) {
    await screen.getByRole('button', '閉じる').tap();
  }

  await screen.getByPlaceholder('例：白ブラウス').fill('白ブラウス');
  await screen.getByText('ブランド').first().tap().catch(() => {});
  await swipeUpUntilVisible(screen, 'button', 'クローゼットに登録', 8);
  await screen.getByRole('button', 'クローゼットに登録').tap();
  await expect(screen.getByText('白ブラウス')).toBeVisible();

  // Open the detail and bump the wear count (was: tapOn point "88%,58%").
  await screen.getByText('白ブラウス').tap();
  await expect(screen.getByText('着用回数')).toBeVisible();
  await screen.getByRole('button', '着た').tap();
  await screen.getByTestId('wear-plus').tap();

  // Edit the name.
  await screen.getByRole('button', '編集').tap();
  await expect(screen.getByText('アイテムを編集')).toBeVisible();
  await screen.getByDisplayValue('白ブラウス').fill('白シャツ');
  await swipeUpUntilVisible(screen, 'button', '変更を保存');
  await screen.getByRole('button', '変更を保存').tap();
  await expect(screen.getByText('白シャツ')).toBeVisible();
});
