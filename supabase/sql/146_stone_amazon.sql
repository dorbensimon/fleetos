-- Stone of Words: Amazon orders.
-- The owner drops the customization zip Amazon sends for each order into /mystone/amazon.
-- The page turns it into the print file and keeps it here as history.
-- Owner only: Amazon buyers' photos never go on the public wall.

create table if not exists public.stone_amazon (
  id            uuid primary key default gen_random_uuid(),
  created_at    timestamptz not null default now(),
  order_id      text not null check (char_length(order_id) between 1 and 40),
  order_item_id text not null unique check (char_length(order_item_id) between 1 and 40),
  title         text check (char_length(title) <= 300),
  size          text check (char_length(size) <= 20),
  style         text not null check (style in ('full', 'post')),
  stone         text not null check (stone in ('white', 'cream')),
  username      text check (char_length(username) <= 60),
  location      text check (char_length(location) <= 80),
  image_path    text not null unique check (image_path ~ '^[0-9a-f-]{36}\.png$')
);
create index if not exists stone_amazon_created_idx on public.stone_amazon (created_at desc);

alter table public.stone_amazon enable row level security;
revoke all on public.stone_amazon from anon, authenticated;
grant select, delete on public.stone_amazon to authenticated;
grant insert (order_id, order_item_id, title, size, style, stone, username, location, image_path)
  on public.stone_amazon to authenticated;

drop policy if exists stone_amazon_owner_all on public.stone_amazon;
create policy stone_amazon_owner_all on public.stone_amazon
  for all to authenticated
  using ((select private.current_role_name()) = 'owner')
  with check ((select private.current_role_name()) = 'owner');

-- Private bucket for the print files: PNG only, 10 MB each. Read through signed links.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('stone-amazon', 'stone-amazon', false, 10485760, array['image/png'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists stone_amazon_owner_file_read on storage.objects;
create policy stone_amazon_owner_file_read on storage.objects
  for select to authenticated
  using (bucket_id = 'stone-amazon' and (select private.current_role_name()) = 'owner');

drop policy if exists stone_amazon_owner_file_add on storage.objects;
create policy stone_amazon_owner_file_add on storage.objects
  for insert to authenticated
  with check (bucket_id = 'stone-amazon' and (select private.current_role_name()) = 'owner');

drop policy if exists stone_amazon_owner_file_delete on storage.objects;
create policy stone_amazon_owner_file_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'stone-amazon' and (select private.current_role_name()) = 'owner');
