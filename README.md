# Nova Commerce

Responsive multi-vendor marketplace frontend connected to Supabase.

## Stack
- Static HTML/CSS/JavaScript frontend (Vercel-ready)
- Supabase Auth (email/password)
- Supabase Postgres (profiles, categories, products, carts, orders, wishlists, reviews, support tickets, seller payouts)
- Row Level Security (RLS) for customer, seller and admin boundaries
- Supabase Storage product-images bucket

## Setup
1. Open the Supabase project linked to this app.
2. Run `supabase/migrations/20261223000000_nova_commerce_backend.sql` in Supabase SQL Editor.
3. In Authentication → URL Configuration, set the Vercel production URL and allowed preview/local URLs.
4. Enable Email authentication. Keep email confirmation enabled for production and configure SMTP.
5. Register your own account. To grant the first admin, run this manually in SQL Editor:
   ```sql
   update public.profiles set role='admin'
   where id=(select id from auth.users where email='YOUR_ADMIN_EMAIL');
   ```
   Replace the placeholder with your email. Never expose admin role editing in the frontend.
6. The frontend uses only the project's public publishable key. Never put service-role/secret keys in browser code or GitHub.

## Included demo data
The migration inserts 8 sample products and 8 categories. They are sample catalog data, not real stock or offers.

## Included functionality
- Secure Supabase email/password authentication; no browser-stored passwords or demo admin password
- Public catalog with search and category filters
- Authenticated cross-device cart
- Atomic checkout RPC that validates current stock/prices and creates a pending order (no payment charged)
- Seller product publishing and account dashboard
- Admin product management and platform counts (admin profile must be granted manually)
- Support ticket creation
- Public product-image storage bucket with seller-owned folder upload restrictions

## Production checklist
This is a backend foundation, not a complete live commerce operation. Before taking real orders, integrate a payment provider with server-side verified webhooks; add shipping/address management, tax/invoice rules, refunds, commission and payout automation, seller verification where legally required, moderation, audit logs, email notifications, abuse controls, monitoring, backups, and legal/privacy pages. Never store card numbers or CVV.

## Deploy
The root `index.html` is static. Deploy with Vercel using no build command and the repository root as the output directory. New commits to `main` can trigger deployments when the repository is connected.
