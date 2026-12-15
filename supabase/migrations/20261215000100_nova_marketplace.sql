-- Nova Commerce marketplace foundation
create extension if not exists pgcrypto;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, nullif(new.raw_user_meta_data ->> 'display_name', ''))
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function private.handle_new_user() from public, anon, authenticated;
drop trigger if exists on_auth_user_created_nova on auth.users;
create trigger on_auth_user_created_nova
after insert on auth.users
for each row execute function private.handle_new_user();

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text,
  parent_id uuid references public.categories(id) on delete set null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.seller_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  business_name text not null,
  slug text not null unique,
  description text,
  country_code char(2),
  status text not null default 'pending' check (status in ('pending','approved','rejected','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.seller_profiles(id) on delete restrict,
  category_id uuid references public.categories(id) on delete set null,
  name text not null,
  slug text not null,
  description text,
  sku text,
  price numeric(12,2) not null check (price >= 0),
  currency char(3) not null default 'USD',
  inventory_quantity integer not null default 0 check (inventory_quantity >= 0),
  status text not null default 'draft' check (status in ('draft','active','archived','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (seller_id, slug),
  unique (seller_id, sku)
);

create table public.product_images (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  storage_path text not null,
  alt_text text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  unique (storage_path)
);

create table public.addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  recipient_name text not null,
  phone text,
  address_line1 text not null,
  address_line2 text,
  city text not null,
  region text,
  postal_code text,
  country_code char(2) not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.carts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.cart_items (
  id uuid primary key default gen_random_uuid(),
  cart_id uuid not null references public.carts(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  quantity integer not null check (quantity > 0),
  created_at timestamptz not null default now(),
  unique (cart_id, product_id)
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references auth.users(id) on delete restrict,
  order_number text not null unique,
  status text not null default 'pending' check (status in ('pending','confirmed','processing','shipped','delivered','cancelled','refunded')),
  currency char(3) not null default 'USD',
  subtotal numeric(12,2) not null check (subtotal >= 0),
  shipping_total numeric(12,2) not null default 0 check (shipping_total >= 0),
  commission_total numeric(12,2) not null default 0 check (commission_total >= 0),
  grand_total numeric(12,2) not null check (grand_total >= 0),
  shipping_address jsonb not null,
  payment_status text not null default 'unpaid' check (payment_status in ('unpaid','pending','paid','failed','refunded')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  seller_id uuid not null references public.seller_profiles(id) on delete restrict,
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  commission_amount numeric(12,2) not null default 0 check (commission_amount >= 0),
  created_at timestamptz not null default now()
);

create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  buyer_id uuid not null references auth.users(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  title text,
  body text,
  created_at timestamptz not null default now(),
  unique (product_id, buyer_id)
);

create table public.platform_settings (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);
insert into public.platform_settings(key, value)
values ('commission_percent', 'null'::jsonb)
on conflict (key) do nothing;

create index products_public_listing_idx on public.products(status, created_at desc);
create index products_seller_idx on public.products(seller_id, created_at desc);
create index order_buyer_idx on public.orders(buyer_id, created_at desc);
create index order_items_seller_idx on public.order_items(seller_id, order_id);
create index reviews_product_idx on public.reviews(product_id, created_at desc);

create or replace function private.is_admin()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false);
$$;
revoke all on function private.is_admin() from public;
grant usage on schema private to authenticated;
grant execute on function private.is_admin() to authenticated;

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.seller_profiles enable row level security;
alter table public.products enable row level security;
alter table public.product_images enable row level security;
alter table public.addresses enable row level security;
alter table public.carts enable row level security;
alter table public.cart_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.reviews enable row level security;
alter table public.platform_settings enable row level security;

create policy "Profiles readable by owner or admin" on public.profiles for select to authenticated
using (id = (select auth.uid()) or (select private.is_admin()));
create policy "Profiles inserted by owner" on public.profiles for insert to authenticated
with check (id = (select auth.uid()));
create policy "Profiles updated by owner" on public.profiles for update to authenticated
using (id = (select auth.uid())) with check (id = (select auth.uid()));
grant select, insert on public.profiles to authenticated;
grant update (display_name, avatar_url, updated_at) on public.profiles to authenticated;

create policy "Active categories are public" on public.categories for select to anon, authenticated
using (is_active or (select private.is_admin()));
create policy "Admins manage categories" on public.categories for all to authenticated
using ((select private.is_admin())) with check ((select private.is_admin()));
grant select on public.categories to anon, authenticated;
grant all on public.categories to authenticated;

create policy "Seller profile visible to owner or admin" on public.seller_profiles for select to authenticated
using (user_id = (select auth.uid()) or (select private.is_admin()));
create policy "Users apply to become sellers" on public.seller_profiles for insert to authenticated
with check (user_id = (select auth.uid()) and status = 'pending');
create policy "Seller edits own business details" on public.seller_profiles for update to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Admins manage seller profiles" on public.seller_profiles for all to authenticated
using ((select private.is_admin())) with check ((select private.is_admin()));
grant select, insert on public.seller_profiles to authenticated;
grant update (business_name, slug, description, country_code, updated_at) on public.seller_profiles to authenticated;

create policy "Published products are public" on public.products for select to anon, authenticated
using (status = 'active' or exists (
  select 1 from public.seller_profiles s
  where s.id = seller_id and s.user_id = (select auth.uid())
) or (select private.is_admin()));
create policy "Approved sellers create products" on public.products for insert to authenticated
with check (exists (
  select 1 from public.seller_profiles s
  where s.id = seller_id and s.user_id = (select auth.uid()) and s.status = 'approved'
));
create policy "Sellers update own products" on public.products for update to authenticated
using (exists (
  select 1 from public.seller_profiles s
  where s.id = seller_id and s.user_id = (select auth.uid()) and s.status = 'approved'
)) with check (exists (
  select 1 from public.seller_profiles s
  where s.id = seller_id and s.user_id = (select auth.uid()) and s.status = 'approved'
));
create policy "Sellers delete own products" on public.products for delete to authenticated
using (exists (
  select 1 from public.seller_profiles s
  where s.id = seller_id and s.user_id = (select auth.uid()) and s.status = 'approved'
));
create policy "Admins manage products" on public.products for all to authenticated
using ((select private.is_admin())) with check ((select private.is_admin()));
grant select on public.products to anon, authenticated;
grant insert, update, delete on public.products to authenticated;

create policy "Product images follow product visibility" on public.product_images for select to anon, authenticated
using (exists (select 1 from public.products p where p.id = product_id and p.status = 'active')
  or exists (select 1 from public.products p join public.seller_profiles s on s.id=p.seller_id where p.id=product_id and s.user_id=(select auth.uid()))
  or (select private.is_admin()));
create policy "Approved sellers manage own product images" on public.product_images for all to authenticated
using (exists (select 1 from public.products p join public.seller_profiles s on s.id=p.seller_id where p.id=product_id and s.user_id=(select auth.uid()) and s.status='approved'))
with check (exists (select 1 from public.products p join public.seller_profiles s on s.id=p.seller_id where p.id=product_id and s.user_id=(select auth.uid()) and s.status='approved'));
grant select on public.product_images to anon, authenticated;
grant insert, update, delete on public.product_images to authenticated;

create policy "Owners manage addresses" on public.addresses for all to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
grant select, insert, update, delete on public.addresses to authenticated;

create policy "Owners manage carts" on public.carts for all to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
grant select, insert, update, delete on public.carts to authenticated;

create policy "Cart items belong to cart owner" on public.cart_items for all to authenticated
using (exists (select 1 from public.carts c where c.id=cart_id and c.user_id=(select auth.uid())))
with check (exists (select 1 from public.carts c where c.id=cart_id and c.user_id=(select auth.uid())));
grant select, insert, update, delete on public.cart_items to authenticated;

create policy "Buyers and involved sellers read orders" on public.orders for select to authenticated
using (buyer_id = (select auth.uid()) or (select private.is_admin()) or exists (
  select 1 from public.order_items oi join public.seller_profiles s on s.id=oi.seller_id
  where oi.order_id=id and s.user_id=(select auth.uid())
));
create policy "Buyers and involved sellers read order items" on public.order_items for select to authenticated
using (exists (select 1 from public.orders o where o.id=order_id and o.buyer_id=(select auth.uid()))
  or exists (select 1 from public.seller_profiles s where s.id=seller_id and s.user_id=(select auth.uid()))
  or (select private.is_admin()));
grant select on public.orders, public.order_items to authenticated;

create policy "Published product reviews are public" on public.reviews for select to anon, authenticated
using (true);
create policy "Buyers review products they purchased" on public.reviews for insert to authenticated
with check (buyer_id=(select auth.uid()) and exists (
  select 1 from public.order_items oi join public.orders o on o.id=oi.order_id
  where oi.product_id=product_id and o.buyer_id=(select auth.uid()) and o.status='delivered'
));
create policy "Review owners edit own reviews" on public.reviews for update to authenticated
using (buyer_id=(select auth.uid())) with check (buyer_id=(select auth.uid()));
grant select on public.reviews to anon, authenticated;
grant insert, update on public.reviews to authenticated;

create policy "Admins read platform settings" on public.platform_settings for select to authenticated
using ((select private.is_admin()));
create policy "Admins manage platform settings" on public.platform_settings for all to authenticated
using ((select private.is_admin())) with check ((select private.is_admin()));
grant select, insert, update, delete on public.platform_settings to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-media', 'product-media', true, 10485760, array['image/jpeg','image/png','image/webp','image/avif'])
on conflict (id) do nothing;

create policy "Product media is publicly readable" on storage.objects for select to anon, authenticated
using (bucket_id = 'product-media');
create policy "Approved sellers upload product media to own folder" on storage.objects for insert to authenticated
with check (
  bucket_id = 'product-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.seller_profiles s where s.user_id=(select auth.uid()) and s.status='approved')
);
create policy "Sellers update own product media" on storage.objects for update to authenticated
using (bucket_id='product-media' and owner_id=(select auth.uid())::text)
with check (bucket_id='product-media' and owner_id=(select auth.uid())::text);
create policy "Sellers delete own product media" on storage.objects for delete to authenticated
using (bucket_id='product-media' and owner_id=(select auth.uid())::text);
