# Nova Commerce

Responsive multi-vendor marketplace frontend connected to Supabase.

## Stack
- Static HTML/CSS/JavaScript frontend (Vercel-ready)
- Supabase Auth (email/password; instant signup when email confirmation is disabled)
- Supabase Postgres with row-level security
- Supabase Storage product-images bucket
- GitHub repository deploys to Vercel when connected

## Setup
1. In Supabase, open **Authentication → Providers → Email** and turn **Confirm email OFF**. This is required for the requested normal signup without email verification. The app validates password confirmation locally and creates the session immediately. If Confirm email stays on, Supabase intentionally returns no session until the email link is used.
2. In **Authentication → URL Configuration**, set your production Vercel URL and allowed preview/local URLs.
3. Enable email/password sign-in. Use the frontend registration form to create customer or seller accounts.
4. To grant your own account the first admin role, run this manually in SQL Editor after registering:
   ```sql
   update public.profiles set role='admin'
   where id=(select id from auth.users where email='YOUR_ADMIN_EMAIL');
   ```
   Replace the placeholder with your email. Never expose admin role editing in the frontend.
5. The frontend uses only the public publishable key. Never put a service-role or secret key in browser code or GitHub.

## Included demo data
The migration inserts 8 sample products and 8 categories. These are sample catalog data, not real stock or offers. Demo users are not pre-created; create users through Auth so passwords are securely hashed.

## Included functionality
- Email/password registration and login; no email-verification step when Confirm email is disabled
- Password confirmation and minimum 8-character client-side validation
- Automatic customer/seller profile creation through an Auth trigger
- Public catalog with search and category filters
- Authenticated cross-device cart
- Atomic checkout RPC that validates live stock/prices and creates a pending order (no payment charged)
- Seller product publishing and account dashboard
- Admin product management and platform counts (admin role must be granted manually)
- Support ticket creation
- Public product-image storage bucket with seller-owned folder upload restrictions
- RLS on all marketplace tables

## Production checklist
This is a working marketplace foundation, not yet a complete live commerce operation. Before accepting real orders, integrate a payment provider with server-side verified webhooks; add shipping/address management, tax/invoice rules, refunds, commission and payout automation, seller verification where legally required, moderation, audit logs, email notifications, abuse controls, monitoring, backups, and legal/privacy pages. Never store card numbers or CVV.

## Deploy
The root `index.html` is static. Deploy with Vercel using no build command and the repository root as the output directory. Commits to `main` can trigger deployments when the repository is connected.
