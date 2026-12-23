import { readFileSync } from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';

const html = readFileSync('index.html', 'utf8');
const migration = readFileSync('supabase/migrations/20261223000000_nova_commerce_backend.sql', 'utf8');
const permissionsMigration = readFileSync('supabase/migrations/20261223000100_tighten_seller_payout_permissions.sql', 'utf8');

const scripts = [];
let cursor = 0;
while (true) {
  const start = html.indexOf('<script', cursor);
  if (start < 0) break;
  const openEnd = html.indexOf('>', start);
  const close = html.indexOf('</script>', openEnd);
  if (openEnd < 0 || close < 0) break;
  const source = html.slice(openEnd + 1, close);
  if (source.trim()) scripts.push(source);
  cursor = close + 9;
}
assert.ok(scripts.length >= 1, 'Expected an inline application script');
for (const [index, source] of scripts.entries()) {
  new vm.Script(source, { filename: 'inline-script-' + index + '.js' });
}

for (const id of ['productGrid', 'cartModal', 'regEmail', 'loginEmail', 'supportSubject', 'supportMessage']) {
  assert.ok(html.includes('id="' + id + '"'), 'Missing required UI element: ' + id);
}
assert.ok(html.includes('sb_publishable_'), 'Frontend should use a publishable Supabase key');
assert.ok(html.includes('id="regPasswordConfirm"'), 'Registration must confirm the password');
assert.ok(html.includes('password!==passwordConfirm'), 'Registration must reject mismatched passwords');
assert.ok(!html.includes('Check your email to confirm your account'), 'The UI must not instruct users to verify email');
assert.ok(!html.includes('service_role'), 'Never expose a service-role key in the frontend');
assert.ok(!html.includes('admin@nova.test') && !html.includes('nova123'), 'Demo admin credentials must not remain');
assert.ok(!html.includes('nova_users'), 'Plaintext browser account storage must not remain');

for (const table of ['profiles','categories','products','carts','cart_items','orders','order_items','wishlists','reviews','support_tickets','seller_payouts']) {
  assert.ok(migration.includes('alter table public.' + table + ' enable row level security'), 'RLS missing for ' + table);
}
assert.ok(migration.includes('create or replace function public.checkout_cart()'), 'Missing server-side checkout function');
assert.ok(migration.includes('revoke all on function public.checkout_cart() from public,anon'), 'Checkout RPC should not be public');
assert.ok(migration.includes('stock_quantity=stock_quantity-v_item.quantity'), 'Checkout must decrement stock');
assert.ok(permissionsMigration.includes('payouts admin update'), 'Payout mutations must be admin-only');
assert.ok(permissionsMigration.includes('grant select, insert, update, delete on public.seller_payouts to authenticated'), 'Payout privileges must be granted and constrained by RLS');
console.log('Nova Commerce static smoke tests passed.');
