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
