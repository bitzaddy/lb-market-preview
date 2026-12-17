-- LB Market initial Supabase schema
-- Apply in a new Supabase project's SQL editor or as a migration.
-- This file intentionally does not create any public access to identity documents.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  account_type text not null default 'individual' check (account_type in ('individual','business')),
  full_name text,
  business_name text,
  email text,
  phone text,
  whatsapp_phone text,
  state text,
  lga text,
  area text,
  role text not null default 'advertiser' check (role in ('advertiser','sales','admin')),
  verification_status text not null default 'not_submitted' check (verification_status in ('not_submitted','pending','approved','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.profile_private_details (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  residential_address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.advertiser_verifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  document_type text not null check (document_type in ('nin_slip','national_id','passport','drivers_licence','voters_card','cac_certificate','other')),
  document_path text not null,
  representative_full_name text,
  review_status text not null default 'pending' check (review_status in ('pending','approved','rejected')),
  reviewer_id uuid references public.profiles(id),
  review_note text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create table if not exists public.listings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete restrict,
  slug text not null unique,
  reference_code text not null unique default ('LB-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,10))),
  category text not null check (category in ('Property','Cars','Computers & Laptops','Mobile Phones & Accessories','Jobs & Services','Electronics')),
  subcategory text,
  title text not null,
  description text not null,
  price numeric(14,2),
  currency text not null default 'NGN',
  price_type text not null default 'fixed' check (price_type in ('fixed','negotiable','call_for_price')),
  condition text check (condition in ('brand_new','foreign_used','nigerian_used','used','not_applicable')),
  state text not null,
  lga text,
  area text,
  status text not null default 'draft' check (status in ('draft','pending_review','published','rejected','expired','sold','archived')),
  moderation_note text,
  published_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint listing_price_required check (price_type = 'call_for_price' or price is not null)
);

create table if not exists public.listing_media (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id) on delete cascade,
  storage_path text not null,
  media_type text not null default 'image' check (media_type in ('image','video')),
  alt_text text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.listing_events (
  id bigint generated always as identity primary key,
  listing_id uuid not null references public.listings(id) on delete cascade,
  event_type text not null check (event_type in ('view','open','whatsapp_click','phone_click','share')),
  source text check (source in ('facebook','instagram','tiktok','google','whatsapp','direct','organic','referral','other')),
  session_key text,
  occurred_at timestamptz not null default now()
);

create table if not exists public.membership_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  plan text not null check (plan in ('basic','premium')),
  status text not null default 'pending' check (status in ('pending','active','cancelled','expired','failed')),
  starts_at timestamptz,
  ends_at timestamptz,
  provider text,
  provider_reference text,
  created_at timestamptz not null default now()
);

create table if not exists public.reward_balances (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.reward_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  reward_type text not null check (reward_type in ('top_spot','listing_boost','shopping_discount','points')),
  source text not null check (source in ('task','admin','promotion','purchase')),
  source_reference text,
  status text not null default 'earned' check (status in ('earned','redeemed','expired','revoked')),
  benefit_payload jsonb not null default '{}'::jsonb,
  earned_at timestamptz not null default now(),
  expires_at timestamptz
);

-- LB Media remains a separate platform. These records only represent tasks
-- that LB Market has explicitly approved for its members to complete.
create table if not exists public.reward_tasks (
  id uuid primary key default gen_random_uuid(),
  external_campaign_ref text,
  campaign_source text not null default 'lb_market' check (campaign_source in ('lb_market','lb_media')),
  title text not null,
  description text not null,
  task_type text not null,
  reward_type text not null check (reward_type in ('top_spot','listing_boost','shopping_discount','points')),
  reward_payload jsonb not null default '{}'::jsonb,
  status text not null default 'draft' check (status in ('draft','active','paused','completed','cancelled')),
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.reward_task_completions (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.reward_tasks(id) on delete restrict,
  user_id uuid not null references public.profiles(id) on delete cascade,
  completion_status text not null default 'submitted' check (completion_status in ('submitted','verified','rejected')),
  evidence_reference text,
  verified_by uuid references public.profiles(id),
  submitted_at timestamptz not null default now(),
  verified_at timestamptz,
  unique(task_id,user_id)
);

create table if not exists public.sales_leads (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid references public.listings(id) on delete set null,
  advertiser_id uuid not null references public.profiles(id) on delete cascade,
  assigned_to uuid references public.profiles(id),
  lead_status text not null default 'new' check (lead_status in ('new','awaiting_contact','contacted','follow_up','converted','unsuccessful')),
  next_follow_up_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sales_leads_listing_unique unique (listing_id)
);

create table if not exists public.sales_lead_activities (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.sales_leads(id) on delete cascade,
  actor_id uuid not null references public.profiles(id),
  activity_type text not null check (activity_type in ('call','whatsapp','email','note','status_change','follow_up')),
  outcome text,
  notes text,
  created_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at before update on public.profiles
for each row execute function public.set_updated_at();
drop trigger if exists listings_set_updated_at on public.listings;
create trigger listings_set_updated_at before update on public.listings
for each row execute function public.set_updated_at();

create or replace function public.create_sales_lead_for_published_listing()
returns trigger language plpgsql security definer set search_path = public as $
begin
  if new.status = 'published' and old.status is distinct from 'published' then
    insert into public.sales_leads (listing_id, advertiser_id, lead_status)
    values (new.id, new.user_id, 'new')
    on conflict (listing_id) do nothing;
  end if;
  return new;
end;
$;
drop trigger if exists listing_published_create_sales_lead on public.listings;
create trigger listing_published_create_sales_lead
after update of status on public.listings
for each row execute function public.create_sales_lead_for_published_listing();

drop trigger if exists sales_leads_set_updated_at on public.sales_leads;
create trigger sales_leads_set_updated_at before update on public.sales_leads
for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email, phone)
  values (
    new.id,
    nullif(new.raw_user_meta_data->>'full_name',''),
    new.email,
    nullif(new.raw_user_meta_data->>'phone','')
  ) on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

-- Do not allow an advertiser to grant themselves admin/sales privileges or
-- approve their own identity documents by editing their profile row.
create or replace function public.guard_profile_privileges()
returns trigger language plpgsql as $$
begin
  if auth.uid() is not null and auth.uid() = old.id then
    if new.role is distinct from old.role
       or new.verification_status is distinct from old.verification_status then
      raise exception 'Role and verification status can only be changed by authorised administrators';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_guard_privileges on public.profiles;
create trigger profiles_guard_privileges before update on public.profiles
for each row execute function public.guard_profile_privileges();

-- SECURITY DEFINER helper avoids recursive RLS checks when policies inspect roles.
create or replace function public.current_app_role()
returns text
language sql
stable
security definer
set search_path = public
as $
  select role from public.profiles where id = auth.uid()
$;

alter table public.profiles enable row level security;
alter table public.profile_private_details enable row level security;
alter table public.advertiser_verifications enable row level security;
alter table public.listings enable row level security;
alter table public.listing_media enable row level security;
alter table public.listing_events enable row level security;
alter table public.membership_subscriptions enable row level security;
alter table public.reward_balances enable row level security;
alter table public.reward_transactions enable row level security;
alter table public.reward_tasks enable row level security;
alter table public.reward_task_completions enable row level security;
alter table public.sales_leads enable row level security;
alter table public.sales_lead_activities enable row level security;

-- Profiles: an advertiser can see/edit only their own profile.
drop policy if exists "profiles_read_own_or_admin" on public.profiles;
create policy "profiles_read_own_or_admin" on public.profiles
for select to authenticated
using (
  id = auth.uid()
  or public.current_app_role() = 'admin'
  or (
    public.current_app_role() = 'sales'
    and exists (
      select 1 from public.sales_leads sl
      where sl.advertiser_id = profiles.id
        and (sl.assigned_to = auth.uid() or sl.assigned_to is null)
    )
  )
);
drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "private_details_read_own_or_admin" on public.profile_private_details;
create policy "private_details_read_own_or_admin" on public.profile_private_details
for select to authenticated using (user_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists "private_details_insert_own" on public.profile_private_details;
create policy "private_details_insert_own" on public.profile_private_details
for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "private_details_update_own" on public.profile_private_details;
create policy "private_details_update_own" on public.profile_private_details
for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Verification records and private ID paths are never publicly readable.

drop policy if exists "profiles_admin_update" on public.profiles;
create policy "profiles_admin_update" on public.profiles
for update to authenticated
using (public.current_app_role() = 'admin')
with check (public.current_app_role() = 'admin');

create or replace function public.sync_verification_status()
returns trigger language plpgsql security definer set search_path = public as $
begin
  if tg_op = 'INSERT' then
    update public.profiles set verification_status = 'pending' where id = new.user_id;
  elsif tg_op = 'UPDATE' and new.review_status in ('approved','rejected') then
    update public.profiles set verification_status = new.review_status where id = new.user_id;
  end if;
  return new;
end;
$;
drop trigger if exists verification_status_sync on public.advertiser_verifications;
create trigger verification_status_sync
after insert or update of review_status on public.advertiser_verifications
for each row execute function public.sync_verification_status();

drop policy if exists "verification_insert_own" on public.advertiser_verifications;
create policy "verification_insert_own" on public.advertiser_verifications
for insert to authenticated with check (
  user_id = auth.uid()
  and review_status = 'pending'
  and document_path like auth.uid()::text || '/%'
);
drop policy if exists "verification_read_own_or_admin" on public.advertiser_verifications;
create policy "verification_read_own_or_admin" on public.advertiser_verifications
for select to authenticated using (user_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists "verification_admin_update" on public.advertiser_verifications;
create policy "verification_admin_update" on public.advertiser_verifications
for update to authenticated using (public.current_app_role() = 'admin') with check (public.current_app_role() = 'admin');

-- Public visitors can read published adverts; owners can read their own.
drop policy if exists "listings_public_read_published" on public.listings;
create policy "listings_public_read_published" on public.listings
for select to anon, authenticated
using (status = 'published' or user_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists "listings_insert_own_draft" on public.listings;
create policy "listings_insert_own_draft" on public.listings
for insert to authenticated
with check (user_id = auth.uid() and status = 'draft');
drop policy if exists "listings_update_own_nonpublished" on public.listings;
create policy "listings_update_own_nonpublished" on public.listings
for update to authenticated
using (user_id = auth.uid() and status in ('draft','rejected','expired'))
with check (user_id = auth.uid() and status in ('draft','pending_review','rejected','expired'));
drop policy if exists "listings_admin_manage" on public.listings;
create policy "listings_admin_manage" on public.listings
for all to authenticated
using (public.current_app_role() = 'admin')
with check (public.current_app_role() = 'admin');

-- Minimal public contact card: only advertisers with a published listing
-- appear here. Residential address and identity documents are excluded.
create or replace view public.advertiser_public_profiles as
select p.id, p.account_type, p.full_name, p.business_name, p.phone,
       p.whatsapp_phone, p.state
from public.profiles p
where exists (
  select 1 from public.listings l
  where l.user_id = p.id and l.status = 'published'
);
grant select on public.advertiser_public_profiles to anon, authenticated;

drop policy if exists "listing_media_read_for_visible_listing" on public.listing_media;
create policy "listing_media_read_for_visible_listing" on public.listing_media
for select to anon, authenticated using (exists (
  select 1 from public.listings l where l.id = listing_id
  and (l.status = 'published' or l.user_id = auth.uid()
       or public.current_app_role() = 'admin')
));
drop policy if exists "listing_media_owner_manage" on public.listing_media;
create policy "listing_media_owner_manage" on public.listing_media
for all to authenticated using (exists (
  select 1 from public.listings l where l.id = listing_id and l.user_id = auth.uid() and l.status <> 'published'
)) with check (exists (
  select 1 from public.listings l where l.id = listing_id and l.user_id = auth.uid() and l.status <> 'published'
));

-- Analytics events are written through a trusted server/Edge Function only.
-- Advertisers can read aggregate source events for their own adverts.
drop policy if exists "listing_events_owner_read" on public.listing_events;
create policy "listing_events_owner_read" on public.listing_events
for select to authenticated using (exists (
  select 1 from public.listings l where l.id = listing_id and l.user_id = auth.uid()
) or public.current_app_role() = 'admin');

drop policy if exists "membership_read_own_or_admin" on public.membership_subscriptions;
create policy "membership_read_own_or_admin" on public.membership_subscriptions
for select to authenticated using (user_id = auth.uid() or public.current_app_role() = 'admin');

drop policy if exists "reward_balance_read_own_or_admin" on public.reward_balances;
create policy "reward_balance_read_own_or_admin" on public.reward_balances
for select to authenticated using (user_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists "reward_transactions_read_own_or_admin" on public.reward_transactions;
create policy "reward_transactions_read_own_or_admin" on public.reward_transactions
for select to authenticated using (user_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists "reward_tasks_read_active" on public.reward_tasks;
create policy "reward_tasks_read_active" on public.reward_tasks
for select to anon, authenticated using (status = 'active');
drop policy if exists "reward_tasks_admin_manage" on public.reward_tasks;
create policy "reward_tasks_admin_manage" on public.reward_tasks
for all to authenticated using (public.current_app_role() = 'admin') with check (public.current_app_role() = 'admin');
drop policy if exists "task_completion_read_own_or_admin" on public.reward_task_completions;
create policy "task_completion_read_own_or_admin" on public.reward_task_completions
for select to authenticated using (user_id = auth.uid() or public.current_app_role() = 'admin');
drop policy if exists "task_completion_submit_own" on public.reward_task_completions;
create policy "task_completion_submit_own" on public.reward_task_completions
for insert to authenticated with check (user_id = auth.uid() and completion_status = 'submitted');

-- Internal sales team data is private.
drop policy if exists "sales_leads_sales_admin_access" on public.sales_leads;
drop policy if exists "sales_leads_read_assigned" on public.sales_leads;
create policy "sales_leads_read_assigned" on public.sales_leads
for select to authenticated using (
  public.current_app_role() = 'admin'
  or (public.current_app_role() = 'sales' and (assigned_to = auth.uid() or assigned_to is null))
);
drop policy if exists "sales_leads_update_assigned" on public.sales_leads;
create policy "sales_leads_update_assigned" on public.sales_leads
for update to authenticated
using (public.current_app_role() = 'admin' or (public.current_app_role() = 'sales' and (assigned_to = auth.uid() or assigned_to is null)))
with check (public.current_app_role() = 'admin' or (public.current_app_role() = 'sales' and assigned_to = auth.uid()));
drop policy if exists "sales_leads_admin_insert" on public.sales_leads;
create policy "sales_leads_admin_insert" on public.sales_leads
for insert to authenticated with check (public.current_app_role() = 'admin');

drop policy if exists "sales_activities_sales_admin_access" on public.sales_lead_activities;
drop policy if exists "sales_activities_read_assigned" on public.sales_lead_activities;
create policy "sales_activities_read_assigned" on public.sales_lead_activities
for select to authenticated using (
  public.current_app_role() = 'admin'
  or exists (select 1 from public.sales_leads sl where sl.id = lead_id and sl.assigned_to = auth.uid() and public.current_app_role() = 'sales')
);
drop policy if exists "sales_activities_insert_assigned" on public.sales_lead_activities;
create policy "sales_activities_insert_assigned" on public.sales_lead_activities
for insert to authenticated with check (
  actor_id = auth.uid()
  and (
    public.current_app_role() = 'admin'
    or exists (select 1 from public.sales_leads sl where sl.id = lead_id and sl.assigned_to = auth.uid() and public.current_app_role() = 'sales')
  )
);


-- Private listing media bucket; public display URLs should be issued by a
-- server-side function only after checking that the listing is published.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('listing-media','listing-media',false,20971520,
  array['image/jpeg','image/png','image/webp','video/mp4'])
on conflict (id) do nothing;

drop policy if exists "listing_media_upload_own_folder" on storage.objects;
create policy "listing_media_upload_own_folder" on storage.objects
for insert to authenticated with check (
  bucket_id = 'listing-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);
drop policy if exists "listing_media_storage_read_owner_admin" on storage.objects;
create policy "listing_media_storage_read_owner_admin" on storage.objects
for select to authenticated using (
  bucket_id = 'listing-media'
  and ((storage.foldername(name))[1] = auth.uid()::text or public.current_app_role() = 'admin')
);
drop policy if exists "listing_media_storage_delete_owner" on storage.objects;
create policy "listing_media_storage_delete_owner" on storage.objects
for delete to authenticated using (
  bucket_id = 'listing-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Private bucket for identity documents. Never make this bucket public.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('identity-documents','identity-documents',false,10485760,
  array['image/jpeg','image/png','application/pdf'])
on conflict (id) do nothing;

drop policy if exists "identity_docs_upload_own_folder" on storage.objects;
create policy "identity_docs_upload_own_folder" on storage.objects
for insert to authenticated with check (
  bucket_id = 'identity-documents'
  and (storage.foldername(name))[1] = auth.uid()::text
);
drop policy if exists "identity_docs_read_own_or_admin" on storage.objects;
create policy "identity_docs_read_own_or_admin" on storage.objects
for select to authenticated using (
  bucket_id = 'identity-documents'
  and ((storage.foldername(name))[1] = auth.uid()::text
       or public.current_app_role() = 'admin')
);
drop policy if exists "identity_docs_delete_own_pending" on storage.objects;
create policy "identity_docs_delete_own_pending" on storage.objects
for delete to authenticated using (
  bucket_id = 'identity-documents'
  and (storage.foldername(name))[1] = auth.uid()::text
  and not exists (
    select 1 from public.advertiser_verifications v
    where v.document_path = name and v.review_status = 'approved'
  )
);

-- Indexes for marketplace discovery and advertiser reporting.
create index if not exists listings_public_search_idx on public.listings (category,state,area,status,created_at desc);
create index if not exists listings_owner_idx on public.listings (user_id,created_at desc);
create index if not exists listing_events_listing_time_idx on public.listing_events (listing_id,occurred_at desc);
create index if not exists listing_events_source_idx on public.listing_events (source,occurred_at desc);
create unique index if not exists reward_source_reference_unique on public.reward_transactions(source,source_reference);
create index if not exists verification_user_status_idx on public.advertiser_verifications (user_id,review_status);
create index if not exists sales_leads_assignee_status_idx on public.sales_leads (assigned_to,lead_status,created_at desc);
