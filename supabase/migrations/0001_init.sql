-- Hakkari Amatör Lig: temel şema
-- Supabase SQL Editor'de bir kez çalıştırın.

create table if not exists public.teams (
  id          bigint generated always as identity primary key,
  name        text not null unique,
  short_name  text,
  logo_url    text,
  created_at  timestamptz not null default now()
);

create table if not exists public.matches (
  id                 bigint generated always as identity primary key,
  week               int not null default 1,
  home_team_id       bigint not null references public.teams(id),
  away_team_id       bigint not null references public.teams(id),
  kickoff_at         timestamptz not null,
  venue              text,
  status             text not null default 'scheduled'
                     check (status in ('scheduled', 'live', 'finished')),
  home_score         int not null default 0,
  away_score         int not null default 0,
  youtube_video_id   text,          -- canlı yayın / kayıt videosunun kimliği
  stream_started_at  timestamptz,   -- özet anlarını videoda bulmak için
  created_at         timestamptz not null default now(),
  check (home_team_id <> away_team_id)
);

create index if not exists matches_kickoff_idx on public.matches (kickoff_at);

create table if not exists public.match_events (
  id            bigint generated always as identity primary key,
  match_id      bigint not null references public.matches(id) on delete cascade,
  type          text not null check (type in ('goal', 'yellow', 'red', 'highlight')),
  team_side     text check (team_side in ('home', 'away')),
  minute        int,
  player_name   text,
  video_offset  int,   -- yayın başından itibaren saniye
  note          text,
  created_at    timestamptz not null default now()
);

create index if not exists match_events_match_idx on public.match_events (match_id);

-- Yayıncı ve yöneticiler: Supabase Auth kullanıcısı + rol
create table if not exists public.staff (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  role     text not null default 'broadcaster' check (role in ('broadcaster', 'admin'))
);

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff where user_id = auth.uid());
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff where user_id = auth.uid() and role = 'admin');
$$;

alter table public.teams        enable row level security;
alter table public.matches      enable row level security;
alter table public.match_events enable row level security;
alter table public.staff        enable row level security;

-- Herkes okuyabilir
create policy "teams okunur"   on public.teams        for select using (true);
create policy "matches okunur" on public.matches      for select using (true);
create policy "events okunur"  on public.match_events for select using (true);
create policy "staff kendini gorur" on public.staff for select using (user_id = auth.uid());

-- Yayıncılar skor ve olay girer, yöneticiler her şeyi yönetir
create policy "staff mac gunceller" on public.matches for update using (public.is_staff());
create policy "admin mac ekler"     on public.matches for insert with check (public.is_admin());
create policy "admin mac siler"     on public.matches for delete using (public.is_admin());
create policy "admin takim yonetir" on public.teams   for all using (public.is_admin()) with check (public.is_admin());
create policy "staff olay ekler"    on public.match_events for insert with check (public.is_staff());
create policy "staff olay siler"    on public.match_events for delete using (public.is_staff());

-- Canlı skor için realtime
alter publication supabase_realtime add table public.matches;
alter publication supabase_realtime add table public.match_events;
