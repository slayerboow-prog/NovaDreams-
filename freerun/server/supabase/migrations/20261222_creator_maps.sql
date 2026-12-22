-- FREERUN CREATOR: mapas publicados por los jugadores, valoraciones y tiempos.
-- Solo los escribe y lee la función "creator" (clave de servicio). Sin políticas: el cliente
-- nunca toca estas tablas directamente.

create table if not exists public.creator_maps (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  local_id text not null,                       -- id del proyecto en el dispositivo del autor
  name text not null,
  descr text not null default '',
  tags text[] not null default '{}',
  diff smallint not null default 2,
  data jsonb not null,                          -- el mapa completo (ya validado)
  cover text not null default '',               -- portada JPEG en base64 (≤ 60 KB)
  objs integer not null default 0,
  public boolean not null default true,
  allow_copy boolean not null default false,
  plays integer not null default 0,
  rating_sum integer not null default 0,
  rating_n integer not null default 0,
  version integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (author_id, local_id)
);
create index if not exists creator_maps_recent_idx on public.creator_maps (public, updated_at desc);
create index if not exists creator_maps_plays_idx on public.creator_maps (public, plays desc);
alter table public.creator_maps enable row level security;

create table if not exists public.creator_ratings (
  map_id uuid not null references public.creator_maps(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  stars smallint not null check (stars between 1 and 5),
  primary key (map_id, profile_id)
);
alter table public.creator_ratings enable row level security;

-- Mejor tiempo de cada jugador en cada mapa y semana (la clasificación global es el mínimo).
create table if not exists public.creator_scores (
  map_id uuid not null references public.creator_maps(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  week integer not null,
  time_ms integer not null check (time_ms > 0),
  created_at timestamptz not null default now(),
  primary key (map_id, profile_id, week)
);
create index if not exists creator_scores_map_idx on public.creator_scores (map_id, week, time_ms);
alter table public.creator_scores enable row level security;
