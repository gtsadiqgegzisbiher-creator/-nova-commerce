import { readFileSync } from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';

const html = readFileSync('index.html', 'utf8');
const migration = readFileSync('supabase/migrations/20261223000000_nova_commerce_backend.sql', 'utf8');

const scripts = [...html.matchAll(/<script(?:\\s[^>]*)?>([\\s\\S]*?)<\\/script>/gi)]
  .map(match => match[1])
  .filter(source => source.trim().length > 0);
assert.ok(scripts.length >= 1, 'Expected an inline application script');
for (const [index, source] of scripts.entries()) {
  new vm.Script(source, { filename: `inline-script-${index}.js` });
}

for (const id of ['productGrid', 'cartModal', 'regEmail', 'loginEmail', 'supportSubject', 'supportMessage']) {
  assert.ok(html.includes(`id="${id}"`), `Missing required UI element: ${id}`);
}
assert.ok(html.includes('sb_publishable_'), 'Frontend should use a publishable Supabase key');
assert.ok(!html.includes('service_role'), 'Never expose a service-role key in the frontend');
assert.ok(!html.includes('admin@nova.test') && !html.includes('nova123'), 'Demo admin credentials must not remain');
assert.ok(!html.includes('nova_users'), 'Plaintext browser account storage must not remain');

for (const table of ['profiles','categories','products','carts','cart_items','orders','order_items','wishlists','reviews','support_tickets','seller_payouts']) {
  assert.ok(migration.includes(`alter table public.${table} enable row level security`), `RLS missing for ${table}`);
}
assert.ok(migration.includes('create or replace function public.checkout_cart()'), 'Missing server-side checkout function');
assert.ok(migration.includes('revoke all on function public.checkout_cart() from public,anon'), 'Checkout RPC should not be public');
assert.ok(migration.includes('stock_quantity=stock_quantity-v_item.quantity'), 'Checkout must decrement stock');
console.log('Nova Commerce static smoke tests passed.');
