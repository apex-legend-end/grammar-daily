-- Grammar Daily: accounts. Run this once in the Supabase dashboard (SQL Editor > New query > paste > Run).
-- It creates the tables, turns on row-level security so each person can only reach their own rows,
-- and adds two small functions: redeem_code (Premium access codes) and delete_my_account.

-- 1. Each person's saved progress (one row per account)
create table if not exists public.progress (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  data       jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  constraint progress_size check (pg_column_size(data) < 400000)
);
alter table public.progress enable row level security;
revoke all on public.progress from anon;
create policy "progress: read own"   on public.progress for select to authenticated using ((select auth.uid()) = user_id);
create policy "progress: insert own" on public.progress for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "progress: update own" on public.progress for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "progress: delete own" on public.progress for delete to authenticated using ((select auth.uid()) = user_id);

-- 2. Premium on an account. People can read their own; only the functions below (and you) can change it.
create table if not exists public.entitlements (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  pro        boolean not null default false,
  source     text,
  updated_at timestamptz not null default now()
);
alter table public.entitlements enable row level security;
revoke all on public.entitlements from anon, authenticated;
grant select on public.entitlements to authenticated;
create policy "entitlements: read own" on public.entitlements for select to authenticated using ((select auth.uid()) = user_id);

-- 3. Premium access codes (only a one-way fingerprint of each code is stored) and a log of wrong guesses
create table if not exists public.access_codes (
  hash text primary key,
  first_user uuid references auth.users (id) on delete set null,
  first_used_at timestamptz,
  uses integer not null default 0
);
alter table public.access_codes enable row level security;
revoke all on public.access_codes from anon, authenticated;
create table if not exists public.code_attempts (
  user_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default now()
);
alter table public.code_attempts enable row level security;
revoke all on public.code_attempts from anon, authenticated;
create index if not exists code_attempts_user_at on public.code_attempts (user_id, at);

insert into public.access_codes (hash) values
  ('0966566fd4590046e0252bdbe7a4052ea7427b5af03e47fa358b1f0f049501d9'),
  ('25caa1cc7e0622c30fe9235bc56a04cbe580f16d544eb7c86a8319c13f925380'),
  ('29d03b7a267abbfbdfc243be34aa89dacc47021383a93ea03034079990e8c877'),
  ('3c78a73c257ee7c1516dbac1d4b189ca22a7b30f23ea8179a884440d30794e65'),
  ('66bd8a0e173663ee122d722e518bbd328cb290214cd56139962839aa4594210f'),
  ('a1622bb90d6199b8a52b7cb5208f5bcb75dd41be8e0b88c31d522480d5ef4377'),
  ('bb6960b64bb2d203d8432a5db372077f3820fb606e1a3dbcd58a76cfa463d121'),
  ('f40abaf3c0f88f1ce8ce93c885d5b2d4da8ccd646538e3835272b25dacfc59bd'),
  ('fa14185651ae3b30a799a575b6652b3e30274bb45b321e22d4335fafd3996641'),
  ('fd47119689509d6c782b4911c27ccc7fe8f2629be7cf32166b90e28215e81301')
on conflict do nothing;

-- 4. Redeem a code: signed-in people only, at most 10 wrong guesses an hour, one account per code
create or replace function public.redeem_code(code text)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  norm text;
  h text;
  found boolean;
  owner uuid;
begin
  if uid is null then return false; end if;
  -- one guess at a time per person, so many guesses sent at once cannot get past the limit
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text, 0));
  if (select count(*) from public.code_attempts where user_id = uid and at > now() - interval '1 hour') >= 10 then return false; end if;
  norm := upper(regexp_replace(coalesce(code, ''), '[^A-Za-z0-9]', '', 'g'));
  h := encode(extensions.digest('grammar-daily|' || norm, 'sha256'), 'hex');
  select true, first_user into found, owner from public.access_codes where hash = h;
  -- a code belongs to the first account that uses it: it cannot be passed on to a second account
  if length(norm) < 8 or length(norm) > 40 or not coalesce(found, false) or (owner is not null and owner <> uid) then
    insert into public.code_attempts (user_id) values (uid);
    delete from public.code_attempts where at < now() - interval '1 day';
    return false;
  end if;
  update public.access_codes set uses = uses + 1, first_user = coalesce(first_user, uid), first_used_at = coalesce(first_used_at, now()) where hash = h;
  insert into public.entitlements (user_id, pro, source) values (uid, true, 'code')
    on conflict (user_id) do update set pro = true, source = 'code', updated_at = now();
  return true;
end $$;
revoke all on function public.redeem_code(text) from public, anon;
grant execute on function public.redeem_code(text) to authenticated;

-- 5. Let a person delete their own account and everything saved in it
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- 6. Visit counter. Only used when a visitor taps Accept on the cookie banner.
-- Anyone can ADD a record (the website does this). Nobody can READ the records through the website or the API:
-- you read them here in the Supabase dashboard (Table Editor > visits, or the two summary views below).
create table if not exists public.visits (
  id    bigint generated always as identity primary key,
  at    timestamptz not null default now(),
  vid   text not null,
  kind  text not null,
  page  text not null,
  route text,
  mode  text not null default 'web',
  lang  text,
  constraint visits_vid   check (vid ~ '^[a-f0-9]{24}$'),
  constraint visits_kind  check (kind in ('view', 'install')),
  constraint visits_page  check (page ~ '^[A-Za-z0-9._/-]{1,40}$'),
  constraint visits_route check (route is null or route ~ '^[a-z]{2,12}$'),
  constraint visits_mode  check (mode in ('web', 'installed')),
  constraint visits_lang  check (lang is null or lang ~ '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$')
);
create index if not exists visits_at  on public.visits (at);
create index if not exists visits_vid on public.visits (vid, at);
alter table public.visits enable row level security;
revoke all on public.visits from anon, authenticated;
grant insert on public.visits to anon, authenticated;
drop policy if exists "visits: anyone can add" on public.visits;
create policy "visits: anyone can add" on public.visits for insert to anon, authenticated with check (true);

-- Flood guard and tidy-up: at most 300 records a minute for the whole site, at most 120 an hour per visitor,
-- and records older than 400 days are deleted now and then.
create or replace function public.visits_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.visits where at > now() - interval '1 minute') >= 300 then
    raise exception 'too many visits right now' using errcode = '54000';
  end if;
  if (select count(*) from public.visits where vid = new.vid and at > now() - interval '1 hour') >= 120 then
    raise exception 'too many visits from this visitor' using errcode = '54000';
  end if;
  if random() < 0.01 then
    delete from public.visits where at < now() - interval '400 days';
  end if;
  return new;
end $$;
revoke all on function public.visits_guard() from public, anon, authenticated;
drop trigger if exists visits_guard on public.visits;
create trigger visits_guard before insert on public.visits for each row execute function public.visits_guard();

-- A visitor who turns counting off can delete their own records. Only someone who knows the random number can do it.
create or replace function public.forget_visitor(v text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if v is null or v !~ '^[a-f0-9]{24}$' then return; end if;
  delete from public.visits where vid = v;
end $$;
revoke all on function public.forget_visitor(text) from public;
grant execute on function public.forget_visitor(text) to anon, authenticated;

-- Summaries for you (not readable through the website or the API)
create or replace view public.visits_daily with (security_invoker = true) as
  select (at at time zone 'utc')::date as day,
         count(*) filter (where kind = 'view')                          as views,
         count(distinct vid)                                            as visitors,
         count(*) filter (where kind = 'view' and mode = 'installed')   as views_from_installed_app,
         count(*) filter (where kind = 'install')                       as installs
  from public.visits group by 1 order by 1 desc;
create or replace view public.visits_pages with (security_invoker = true) as
  select page, route, count(*) as views, count(distinct vid) as visitors
  from public.visits where kind = 'view' and at > now() - interval '30 days' group by 1, 2 order by 3 desc;
revoke all on public.visits_daily, public.visits_pages from anon, authenticated;
