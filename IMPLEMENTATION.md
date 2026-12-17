# LB Market — implementation roadmap and deployment checklist

## Product rules
- Nigeria-first marketplace; default country Nigeria and currency NGN (₦).
- Six launch categories only: Property, Cars, Computers & Laptops, Mobile Phones & Accessories, Jobs & Services, Electronics.
- Shortlets are a Property subcategory.
- Public visitors can browse and contact sellers without an account.
- Registration is required to advertise, manage adverts, save favourites, access rewards and use dashboards.
- Basic is free. Basic members can optionally complete eligible tasks for temporary boosts, Top Spot privileges and eligible discounts.
- Premium is paid and includes the advertised Premium benefits without promotional tasks.
- No compulsory online buyer-to-seller checkout in the initial launch.
- Individual identity document and business CAC/representative ID review is required in Phase 1. Facial matching/liveness is later.
- LB Media is a separate platform. Only approved task references/results integrate with LB Market.

## Architecture
- Static HTML preview currently hosted on GitHub Pages.
- Supabase is the proposed backend: Auth, Postgres, private Storage, RLS, and Edge Functions.
- A custom production domain and server-side URL routing are needed for clean permanent listing URLs.
- The browser must only use the Supabase publishable/anon key. Never put a service-role key or payment secret in static JavaScript.
- Public listing media should be served through short-lived signed URLs after checking publication status.
- Analytics writes, moderation, role changes, reward issuance, sales lead assignment, and subscription activation must run through trusted server-side functions.

## Current code in this branch
- Initial database schema and RLS migration in `supabase/migrations/001_initial_schema.sql`.
- Supabase setup notes in `supabase/README.md`.
- Homepage/category and membership front-end updates.
- Advert detail template with share and WhatsApp enquiry text.
- Login and advertiser dashboard entry screens.
- Internal sales, admin and rewards experience previews.

## Not live yet
No Supabase project is linked or provisioned from this repository. No SQL has been applied to a real database. Authentication, private uploads, real listing persistence, secure admin screens, analytics, payment subscriptions, task verification, rewards, and API integration are not live. Do not collect real identity documents using the static preview.

## Launch gates
1. Provision Supabase project in the owner's account and configure Auth.
2. Apply migration in a staging project; fix any SQL issues found by execution.
3. Test RLS with anonymous, advertiser, sales and admin users.
4. Add trusted Edge Functions for verification upload metadata, admin moderation, listing publication, signed media URLs, analytics ingestion, lead creation/assignment, reward issuance and subscription webhook verification.
5. Connect frontend config without exposing secrets.
6. Add email/phone verification, abuse/rate limits, spam reporting and moderation controls.
7. Add Nigerian state/LGA/area data and category-specific listing form fields.
8. Add privacy notice, ID retention/deletion schedule, access logs and admin audit trails.
9. Integrate payment provider only for Premium membership and paid promotions, with server-side webhook verification.
10. Test mobile performance, accessibility, share previews, WhatsApp templates, search and backup/restore.
11. Configure production domain, HTTPS, redirects, monitoring and rollback.

## LB Media boundary
LB Market owns member eligibility, task display, completion status and reward issuance. LB Media owns advertiser campaigns, budget, verification and reporting. Use signed API calls/webhooks and a narrow integration contract; do not share databases or merge the products. Reject campaigns that incentivise fake streams/views/engagement.
