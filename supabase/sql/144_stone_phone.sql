-- Stone of Words: the customer leaves a mobile number so the owner can text them
-- when the stone is ready. The number is private: never on the wall, never in the
-- public read grant. Only the platform owner reads it, through stone_order_phones().

alter table public.stone_orders
  add column if not exists phone text check (phone ~ '^\+[0-9]{10,15}$');

grant insert (phone) on public.stone_orders to anon, authenticated;
-- No select grant on phone: the column stays unreadable through the API.

create or replace function public.stone_order_phones()
returns table (id uuid, phone text)
language sql stable security definer set search_path = ''
as $$
  select o.id, o.phone
  from public.stone_orders o
  where o.phone is not null
    and (select private.current_role_name()) = 'owner';
$$;

revoke all on function public.stone_order_phones() from public;
grant execute on function public.stone_order_phones() to authenticated;
