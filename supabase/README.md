# LB Market backend setup (Supabase)

The current GitHub Pages website is a static preview. This migration defines the first backend data and access-control layer; it does not by itself connect the website to a live Supabase project.

## What this migration creates

- Advertiser profiles and roles (advertiser, sales, admin), with residential addresses isolated in a private table.
- A minimal public advertiser contact-card view that excludes residential addresses and identity documents.
- Individual/business identity verification records.
- Marketplace listings for the six agreed launch categories.
- Listing media and private analytics event records.
- Basic/Premium membership records.
- Rewards, eligible tasks, and task-completion records.
- Private sales leads and follow-up activities.
- A private `identity-documents` storage bucket with owner/admin access policies.

## Security decisions

- Public visitors can read published listings only.
- Advertisers can create draft listings and manage their own eligible drafts; publication is reserved for admin review.
- Publishing a listing automatically creates a private sales-team lead.
- Identity documents are stored in a private bucket, never in public listing storage.
- Listing media is also stored in a private bucket; public media URLs should be issued as short-lived signed URLs by a trusted server function after checking listing publication status.
- Advertisers cannot grant themselves admin/sales roles or approve their own verification status.
- Listing analytics writes are intentionally reserved for a trusted server/Edge Function. Do not expose a Supabase service-role key in browser JavaScript.
- LB Media remains a separate service. The schema only has a controlled campaign reference for eligible LB Media tasks; it does not merge the platforms.

## Edge Functions prepared in this branch

- `submit-verification`: accepts metadata for an already-uploaded private identity document and creates a pending review record.
- `publish-listing`: lets a verified advertiser submit an advert for review and lets an admin publish/reject pending adverts.
- `review-verification`: admin-only identity review endpoint.
- `track-listing-event`: records approved event types for published adverts; apply provider-level rate limiting/CAPTCHA before public production use.
- `submit-task-completion`: lets eligible Basic members submit a completion for an active reward task.
- `review-task-completion`: admin verification endpoint that issues the configured reward idempotently.
- `sales-lead-action`: staff-only lead claiming/assignment, status updates, follow-up scheduling and activity logging.

Set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, and a restrictive `ALLOWED_ORIGIN` in the Edge Function environment. The service-role key must never be placed in browser code. These functions are starter implementations and still require execution tests and security review.

## Setup required before live use

1. Create a Supabase project in the owner's account.
2. Apply `supabase/migrations/001_initial_schema.sql` using Supabase migrations or the SQL editor.
3. Configure Auth providers and email/phone verification.
4. Set up an admin bootstrap process securely. Do not let users choose their own role.
5. Configure retention, privacy notice, access logging, backups and deletion processes for identity documents in line with Nigeria's data-protection requirements.
6. Add a server-side/Edge Function for verification submission, admin approval, publishing, analytics event ingestion, sales-lead creation and reward issuance.
7. Connect the frontend using only the project URL and anon/publishable key. Keep service-role credentials server-side.
8. Test RLS using anonymous, advertiser, sales and admin accounts before accepting real identity documents.

## Important

This is a starting schema, not a completed production security audit. Review and test policies in a non-production Supabase project before collecting real IDs or accepting payments. No real user records, payment credentials or identity documents should be entered into the static GitHub Pages preview.
