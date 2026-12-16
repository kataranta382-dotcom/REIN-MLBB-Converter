-- REIN Admin backend foundation (Supabase SQL Editor)
-- Run this migration before deploying the admin-api Edge Functions.
create extension if not exists pgcrypto;

create table if not exists public.rein_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.rein_licenses (
  id uuid primary key default gen_random_uuid(),
  label text not null default '',
  key_hash text not null unique,
  masked_key text not null,
  status text not null default 'active' check (status in ('active','revoked','expired')),
  expires_at timestamptz,
  device_id_hash text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.rein_app_releases (
  id uuid primary key default gen_random_uuid(),
  version text not null,
  build integer not null,
  download_url text not null,
  minimum_version text not null default '1.0.0',
  release_notes text not null default '',
  is_latest boolean not null default true,
  published_at timestamptz not null default now(),
  unique(version, build)
);

create table if not exists public.rein_admin_audit (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id),
  action text not null,
  target_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.rein_admins enable row level security;
alter table public.rein_licenses enable row level security;
alter table public.rein_app_releases enable row level security;
alter table public.rein_admin_audit enable row level security;

-- No direct client policies: all admin reads/writes go through Edge Functions
-- that verify the JWT and require a matching row in rein_admins.
revoke all on public.rein_admins, public.rein_licenses, public.rein_app_releases, public.rein_admin_audit from anon, authenticated;


-- Device metadata shown in REIN Admin. Device ID is an app-scoped UUID, not Apple's UDID.
alter table public.rein_licenses
  add column if not exists device_id text,
  add column if not exists device_model text,
  add column if not exists device_name text,
  add column if not exists ios_version text,
  add column if not exists app_version text,
  add column if not exists device_activated_at timestamptz;
