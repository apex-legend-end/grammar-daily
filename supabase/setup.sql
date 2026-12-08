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
  ('1e1d44e12e5e92f5b729fd1aa02319eb9a7a9a02549ed3acc14e35cc4b0c57c9'),
  ('5a6b40bd0bd3c31909b2ac93f4129a21c57c22ffaf1360e160b5250a6e2dd946'),
  ('5d95d6967e6d9d4dc8026ef06c440c39ba6a1264d3f89008d4097ea9a72fccdd'),
  ('739c694f40463bec6d6bb6f2854bce0f643c3f6bf8890680861c8572c67da9d2'),
  ('74aafe4b0e36dc5d35c244ebb5fd2a2675bb50cc5e748e582d28f6809ebc952d'),
  ('862fb79990ab58dee7333bdd49054cdaf6f3d487d5e9bb894f7c4d7ecb15f0c3'),
  ('9cc7b87a4c7a2e959aa01f869a3f3b4a1daca1c5a69eaf69c2077426ad0d6ea0'),
  ('c5276f4bfd8092fdf3702d18df5aa0339b96bc7b96badf45ca4e19ccb5277aa2'),
  ('e0158e2ada57ac8f0109379eace1ab014de6e06cc853e5c9582ff7c742d176a9'),
  ('ebbd017c8f9dc4e7a79a1f71d95613ae302bcdc5d561fab9e65cb0aa8b8e8fc8')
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
