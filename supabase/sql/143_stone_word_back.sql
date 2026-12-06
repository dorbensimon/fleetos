-- Stone of Words: two new styles with words printed like the store's stones.
--   word: the front is a full photo (like 'full') and the back carries the words.
--         The back gets its own print file, so a word stone has two files.
--   text: words only, on the front. One print file, like the other styles.

alter table public.stone_orders
  add column if not exists words text check (char_length(words) between 1 and 24),
  add column if not exists back_path text unique check (back_path ~ '^[0-9a-f-]{36}\.png$');

alter table public.stone_orders drop constraint if exists stone_orders_style_check;
alter table public.stone_orders
  add constraint stone_orders_style_check check (style in ('full', 'post', 'word', 'text'));

-- Word and text stones always have their words; only a word stone has a back file.
alter table public.stone_orders drop constraint if exists stone_orders_words_check;
alter table public.stone_orders
  add constraint stone_orders_words_check check (
    (style in ('word', 'text')) = (words is not null)
    and (style = 'word') = (back_path is not null));

grant select (words, back_path) on public.stone_orders to anon, authenticated;
grant insert (words, back_path) on public.stone_orders to anon, authenticated;
