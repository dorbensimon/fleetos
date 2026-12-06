-- Stone of Words: count how many people scan the store's QR code.
-- The QR code opens /mystone/?src=qr. The page reports the scan once, with a random
-- visitor id kept in that phone's browser, so the owner sees both scans and people.
-- Nobody reads or writes the table directly; two functions do the work.

create table if not exists public.stone_qr_scans (
  id         bigint generated always as identity primary key,
  scanned_at timestamptz not null default now(),
  visitor    uuid not null
);
create index if not exists stone_qr_scans_at_idx on public.stone_qr_scans (scanned_at);
alter table public.stone_qr_scans enable row level security;
revoke all on public.stone_qr_scans from anon, authenticated;

-- A reload or a second scan within 10 minutes from the same phone counts once.
create or replace function public.stone_qr_scan(p_visitor uuid)
returns void
language sql volatile security definer set search_path = ''
as $$
  insert into public.stone_qr_scans (visitor)
  select p_visitor
  where p_visitor is not null
    and not exists (select 1 from public.stone_qr_scans s
                    where s.visitor = p_visitor and s.scanned_at > now() - interval '10 minutes');
$$;

-- Owner only. "today" and "week" follow the store's clock (US Eastern).
create or replace function public.stone_qr_stats()
returns table (scans bigint, people bigint, today bigint, week bigint)
language sql stable security definer set search_path = ''
as $$
  select count(*),
         count(distinct s.visitor),
         count(*) filter (where (s.scanned_at at time zone 'America/New_York')::date
                                = (now() at time zone 'America/New_York')::date),
         count(*) filter (where s.scanned_at > now() - interval '7 days')
  from public.stone_qr_scans s
  where (select private.current_role_name()) = 'owner';
$$;

revoke all on function public.stone_qr_scan(uuid) from public;
revoke all on function public.stone_qr_stats() from public;
grant execute on function public.stone_qr_scan(uuid) to anon, authenticated;
grant execute on function public.stone_qr_stats() to authenticated;

-- Owner only: scans of the last p_days days, by the store's local day and hour, for the charts.
create or replace function public.stone_qr_hourly(p_days int default 14)
returns table (day date, hour int, scans bigint)
language sql stable security definer set search_path = ''
as $$
  select (s.scanned_at at time zone 'America/New_York')::date,
         extract(hour from s.scanned_at at time zone 'America/New_York')::int,
         count(*)
  from public.stone_qr_scans s
  where (select private.current_role_name()) = 'owner'
    and s.scanned_at > now() - make_interval(days => least(greatest(p_days, 1), 90))
  group by 1, 2;
$$;

revoke all on function public.stone_qr_hourly(int) from public;
grant execute on function public.stone_qr_hourly(int) to authenticated;
