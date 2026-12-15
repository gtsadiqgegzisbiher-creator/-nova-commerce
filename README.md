# Nova Commerce — static frontend

A responsive, animated multi-vendor marketplace prototype. This project is configured for static hosting on Vercel and does not require a build command or package installation.

## Deploy on Vercel

1. Open Vercel and select **Add New → Project**.
2. Import the GitHub repository **gtsadiqgegzisbiher-creator/-nova-commerce**.
3. Set Framework Preset to **Other** and Root Directory to **./**.
4. Leave Build Command, Output Directory, and Install Command empty/default.
5. Deploy.

The site entry point is index.html at the repository root. New commits to main can trigger deployments after the repository is connected to Vercel.

## Frontend prototype limitations

Login, registration, cart, seller listings, and dashboards are browser-only demos using local storage. They are not shared across visitors or devices. The admin demo check is client-side and is not secure. The assistant uses preset replies, not a live AI service. There is no backend, database, real payment processing, order fulfillment, or secure authentication.

Do not use this prototype to collect real customer passwords, payment information, or private data. Add a secure backend and proper authentication, authorization, validation, database, and payment integration before operating a real marketplace.

## External assets

Google Fonts and Font Awesome load from public CDNs, so those fonts and icons need an internet connection.
