-- Nova Commerce marketplace backend. Run once in Supabase SQL Editor.
create schema if not exists private;
revoke all on schema private from public,anon,authenticated;
grant usage on schema private to authenticated;

create table if not exists public.profiles(id uuid primary key references auth.users(id) on delete cascade,full_name text not null default '',avatar_url text,phone text,role text not null default 'customer' check(role in('customer','seller','admin')),created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create or replace function private.is_admin() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin') $$;
grant execute on function private.is_admin() to authenticated;

create table if not exists public.categories(id uuid primary key default gen_random_uuid(),name text not null unique,slug text not null unique,icon text not null default '📦',description text,sort_order int not null default 0,created_at timestamptz not null default now());
create table if not exists public.products(id uuid primary key default gen_random_uuid(),seller_id uuid references public.profiles(id) on delete set null,seller_name text not null default 'Nova Demo Store',category_id uuid references public.categories(id) on delete set null,name text not null,slug text not null unique,description text not null default '',price numeric(12,2) not null check(price>=0),compare_at_price numeric(12,2) check(compare_at_price is null or compare_at_price>=price),currency text not null default 'USD' check(currency ~ '^[A-Z]{3}$'),sku text unique,stock_quantity int not null default 0 check(stock_quantity>=0),image_url text,status text not null default 'active' check(status in('draft','pending','active','rejected','archived')),featured boolean not null default false,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.carts(id uuid primary key default gen_random_uuid(),user_id uuid not null unique references auth.users(id) on delete cascade,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.cart_items(id uuid primary key default gen_random_uuid(),cart_id uuid not null references public.carts(id) on delete cascade,product_id uuid not null references public.products(id) on delete cascade,quantity int not null default 1 check(quantity between 1 and 99),created_at timestamptz not null default now(),unique(cart_id,product_id));
create table if not exists public.orders(id uuid primary key default gen_random_uuid(),order_number text not null unique default('NOVA-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10))),user_id uuid not null references auth.users(id) on delete restrict,status text not null default 'pending' check(status in('pending','confirmed','processing','shipped','delivered','cancelled','refunded')),currency text not null default 'USD',subtotal numeric(12,2) not null default 0 check(subtotal>=0),shipping_amount numeric(12,2) not null default 0 check(shipping_amount>=0),total_amount numeric(12,2) not null default 0 check(total_amount>=0),created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.order_items(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders(id) on delete cascade,product_id uuid references public.products(id) on delete set null,seller_id uuid references public.profiles(id) on delete set null,product_name text not null,unit_price numeric(12,2) not null check(unit_price>=0),quantity int not null check(quantity>0),line_total numeric(12,2) generated always as(unit_price*quantity) stored);
create table if not exists public.wishlists(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,product_id uuid not null references public.products(id) on delete cascade,created_at timestamptz not null default now(),unique(user_id,product_id));
create table if not exists public.reviews(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,product_id uuid not null references public.products(id) on delete cascade,rating smallint not null check(rating between 1 and 5),title text,body text,created_at timestamptz not null default now(),unique(user_id,product_id));
create table if not exists public.support_tickets(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,subject text not null,message text not null,status text not null default 'open' check(status in('open','in_progress','resolved','closed')),created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.seller_payouts(id uuid primary key default gen_random_uuid(),seller_id uuid not null references public.profiles(id) on delete restrict,amount numeric(12,2) not null check(amount>=0),currency text not null default 'USD',status text not null default 'pending' check(status in('pending','approved','paid','rejected')),reference text,created_at timestamptz not null default now());

create or replace function private.touch_updated_at() returns trigger language plpgsql set search_path='' as $$ begin new.updated_at=now();return new;end $$;
create or replace function private.handle_new_user() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.profiles(id,full_name,role) values(new.id,coalesce(new.raw_user_meta_data->>'full_name',''),case when new.raw_user_meta_data->>'account_type'='seller' then 'seller' else 'customer' end) on conflict(id) do nothing;return new;end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function private.handle_new_user();
do $$ declare t text;begin foreach t in array array['profiles','products','carts','orders','support_tickets'] loop execute format('drop trigger if exists touch_updated_at on public.%I',t);execute format('create trigger touch_updated_at before update on public.%I for each row execute function private.touch_updated_at()',t);end loop;end $$;

alter table public.profiles enable row level security;alter table public.categories enable row level security;alter table public.products enable row level security;alter table public.carts enable row level security;alter table public.cart_items enable row level security;alter table public.orders enable row level security;alter table public.order_items enable row level security;alter table public.wishlists enable row level security;alter table public.reviews enable row level security;alter table public.support_tickets enable row level security;alter table public.seller_payouts enable row level security;

drop policy if exists "profiles read own or admin" on public.profiles;create policy "profiles read own or admin" on public.profiles for select to authenticated using(id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "profiles update own" on public.profiles;create policy "profiles update own" on public.profiles for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));
revoke update on public.profiles from authenticated;grant update(full_name,avatar_url,phone) on public.profiles to authenticated;
drop policy if exists "categories public read" on public.categories;create policy "categories public read" on public.categories for select to anon,authenticated using(true);
drop policy if exists "products public and owner read" on public.products;create policy "products public and owner read" on public.products for select to anon,authenticated using(status='active' or seller_id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "seller create products" on public.products;create policy "seller create products" on public.products for insert to authenticated with check(seller_id=(select auth.uid()) and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in('seller','admin')));
drop policy if exists "seller update products" on public.products;create policy "seller update products" on public.products for update to authenticated using(seller_id=(select auth.uid()) or (select private.is_admin())) with check(seller_id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "seller delete products" on public.products;create policy "seller delete products" on public.products for delete to authenticated using(seller_id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "own cart rows" on public.carts;create policy "own cart rows" on public.carts for all to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
drop policy if exists "own cart items" on public.cart_items;create policy "own cart items" on public.cart_items for all to authenticated using(exists(select 1 from public.carts c where c.id=cart_id and c.user_id=(select auth.uid()))) with check(exists(select 1 from public.carts c where c.id=cart_id and c.user_id=(select auth.uid())));
drop policy if exists "orders read own or admin" on public.orders;create policy "orders read own or admin" on public.orders for select to authenticated using(user_id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "order items read own or admin" on public.order_items;create policy "order items read own or admin" on public.order_items for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id and (o.user_id=(select auth.uid()) or (select private.is_admin()))));
drop policy if exists "own wishlist" on public.wishlists;create policy "own wishlist" on public.wishlists for all to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
drop policy if exists "reviews public read" on public.reviews;create policy "reviews public read" on public.reviews for select to anon,authenticated using(true);
drop policy if exists "reviews verified purchase" on public.reviews;create policy "reviews verified purchase" on public.reviews for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.orders o join public.order_items oi on oi.order_id=o.id where o.user_id=(select auth.uid()) and o.status='delivered' and oi.product_id=reviews.product_id));
drop policy if exists "reviews owner update" on public.reviews;create policy "reviews owner update" on public.reviews for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
drop policy if exists "reviews owner delete" on public.reviews;create policy "reviews owner delete" on public.reviews for delete to authenticated using(user_id=(select auth.uid()));
drop policy if exists "support own or admin read" on public.support_tickets;create policy "support own or admin read" on public.support_tickets for select to authenticated using(user_id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "support own create" on public.support_tickets;create policy "support own create" on public.support_tickets for insert to authenticated with check(user_id=(select auth.uid()));
drop policy if exists "support admin update" on public.support_tickets;create policy "support admin update" on public.support_tickets for update to authenticated using((select private.is_admin())) with check((select private.is_admin()));
drop policy if exists "payouts seller or admin read" on public.seller_payouts;create policy "payouts seller or admin read" on public.seller_payouts for select to authenticated using(seller_id=(select auth.uid()) or (select private.is_admin()));
drop policy if exists "payouts admin manage" on public.seller_payouts;create policy "payouts admin manage" on public.seller_payouts for all to authenticated using((select private.is_admin())) with check((select private.is_admin()));

-- Checkout is atomic and checks live stock/prices. It creates a pending order only; no payment is taken.
create or replace function public.checkout_cart() returns jsonb language plpgsql security definer set search_path='' as $$
declare v_uid uuid:=auth.uid();v_cart uuid;v_order uuid;v_total numeric(12,2):=0;v_item record;v_number text;
begin
 if v_uid is null then raise exception 'Authentication required';end if;
 select id into v_cart from public.carts where user_id=v_uid for update;
 if v_cart is null then raise exception 'Your cart is empty';end if;
 for v_item in select ci.product_id,ci.quantity,p.name,p.price,p.seller_id,p.stock_quantity,p.status from public.cart_items ci join public.products p on p.id=ci.product_id where ci.cart_id=v_cart for update of p loop
  if v_item.status<>'active' then raise exception 'A cart product is unavailable';end if;
  if v_item.stock_quantity<v_item.quantity then raise exception 'Insufficient stock for %',v_item.name;end if;
  v_total:=v_total+(v_item.price*v_item.quantity);
 end loop;
 if v_total<=0 then raise exception 'Your cart is empty';end if;
 insert into public.orders(user_id,subtotal,total_amount) values(v_uid,v_total,v_total) returning id,order_number into v_order,v_number;
 for v_item in select ci.product_id,ci.quantity,p.name,p.price,p.seller_id from public.cart_items ci join public.products p on p.id=ci.product_id where ci.cart_id=v_cart loop
  insert into public.order_items(order_id,product_id,seller_id,product_name,unit_price,quantity) values(v_order,v_item.product_id,v_item.seller_id,v_item.name,v_item.price,v_item.quantity);
  update public.products set stock_quantity=stock_quantity-v_item.quantity where id=v_item.product_id;
 end loop;
 delete from public.cart_items where cart_id=v_cart;
 return jsonb_build_object('order_id',v_order,'order_number',v_number,'total',v_total,'status','pending');
end $$;
revoke all on function public.checkout_cart() from public,anon;grant execute on function public.checkout_cart() to authenticated;

grant select on public.categories,public.products,public.reviews to anon,authenticated;
grant select,insert,update,delete on public.products,public.carts,public.cart_items,public.wishlists,public.reviews,public.support_tickets to authenticated;
grant select on public.profiles,public.orders,public.order_items,public.seller_payouts to authenticated;

insert into public.categories(name,slug,icon,description,sort_order) values
('Electronics','electronics','📱','Phones, computers and accessories',1),('Fashion','fashion','👟','Clothing, shoes and accessories',2),('Home & Living','home-living','🏡','Useful items for your home',3),('Gaming','gaming','🎮','Gaming gear and accessories',4),('Sports','sports','⚽','Sports and outdoor essentials',5),('Beauty','beauty','✨','Personal care and beauty accessories',6),('Books','books','📚','Books and learning resources',7),('Accessories','accessories','🎒','Everyday accessories',8) on conflict(slug) do nothing;
insert into public.products(name,slug,description,price,compare_at_price,currency,stock_quantity,status,featured,category_id,seller_name)
select v.name,v.slug,v.description,v.price,v.compare_at_price,'USD',v.stock,'active',v.featured,c.id,'Nova Demo Store' from (values
('NovaBook Air 14','novabook-air-14','Slim laptop for study and everyday work.',799.00,899.00,12,true,'electronics'),
('SmartFit Watch Pro','smartfit-watch-pro','A smart everyday companion with activity tracking.',149.00,179.00,25,true,'electronics'),
('ProSound Wireless Headphones','prosound-wireless-headphones','Comfortable wireless audio for music and calls.',89.99,119.99,30,true,'electronics'),
('CloudStep Sneakers','cloudstep-sneakers','Lightweight everyday sneakers.',59.00,79.00,40,false,'fashion'),
('HomeGlow Desk Lamp','homeglow-desk-lamp','Modern desk lighting for a comfortable workspace.',35.00,45.00,18,false,'home-living'),
('GamePad Wireless','gamepad-wireless','Wireless controller for gaming.',44.00,59.00,20,true,'gaming'),
('Active Sports Bottle','active-sports-bottle','Reusable bottle for daily activity.',18.00,24.00,60,false,'sports'),
('Everyday Backpack','everyday-backpack','Simple backpack with everyday storage.',32.00,42.00,35,false,'accessories')
) as v(name,slug,description,price,compare_at_price,stock,featured,category_slug) join public.categories c on c.slug=v.category_slug on conflict(slug) do nothing;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('product-images','product-images',true,5242880,array['image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
drop policy if exists "product images public read" on storage.objects;create policy "product images public read" on storage.objects for select to anon,authenticated using(bucket_id='product-images');
drop policy if exists "seller upload product images" on storage.objects;create policy "seller upload product images" on storage.objects for insert to authenticated with check(bucket_id='product-images' and (storage.foldername(name))[1]=(select auth.uid())::text and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in('seller','admin')));
drop policy if exists "seller update product images" on storage.objects;create policy "seller update product images" on storage.objects for update to authenticated using(bucket_id='product-images' and (storage.foldername(name))[1]=(select auth.uid())::text) with check(bucket_id='product-images' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists "seller delete product images" on storage.objects;create policy "seller delete product images" on storage.objects for delete to authenticated using(bucket_id='product-images' and (storage.foldername(name))[1]=(select auth.uid())::text);
