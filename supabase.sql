-- Доступний Тернопіль: база точок для Supabase.
-- Скопіюй увесь цей файл у Supabase → SQL Editor → New query і натисни Run.

-- 1. Точки бар'єрів
create table if not exists public.barriers (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  lat         double precision not null check (lat between 49.53 and 49.575),
  lng         double precision not null check (lng between 25.56 and 25.62),
  type        text not null check (type in ('ramp','curb','hole','width','surface','tactile','steps','obstacle')),
  value       text not null check (char_length(value) <= 20),
  est         boolean not null default false,
  note        text not null default '' check (char_length(note) <= 200),
  photo       text not null default '' check (char_length(photo) <= 100),
  device      text not null check (char_length(device) <= 64),
  verified    boolean not null default false,   -- ставить модератор у Table Editor
  resolved    boolean not null default false    -- «виправлено»: точка зникає з карти
);

-- 2. Підтвердження і позначки «вже виправлено» (одна від пристрою на точку)
create table if not exists public.votes (
  point_id    uuid not null references public.barriers(id) on delete cascade,
  device      text not null check (char_length(device) <= 64),
  kind        text not null check (kind in ('confirm','fixed')),
  created_at  timestamptz not null default now(),
  primary key (point_id, device, kind)
);

-- 3. Хто що може: усі читають і додають, змінювати й видаляти може лише модератор (через панель Supabase)
grant usage on schema public to anon, authenticated;
grant select, insert on public.barriers to anon, authenticated;
grant select, insert on public.votes    to anon, authenticated;

alter table public.barriers enable row level security;
alter table public.votes    enable row level security;

drop policy if exists "read barriers" on public.barriers;
create policy "read barriers" on public.barriers for select to anon, authenticated using (true);

drop policy if exists "add barriers" on public.barriers;
create policy "add barriers" on public.barriers for insert to anon, authenticated
  with check (verified = false and resolved = false);

drop policy if exists "read votes" on public.votes;
create policy "read votes" on public.votes for select to anon, authenticated using (true);

drop policy if exists "add votes" on public.votes;
create policy "add votes" on public.votes for insert to anon, authenticated with check (true);

-- 4. Фото: публічне сховище, куди можна лише додавати
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 3145728, array['image/jpeg'])
on conflict (id) do nothing;

drop policy if exists "upload photos" on storage.objects;
create policy "upload photos" on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'photos');
