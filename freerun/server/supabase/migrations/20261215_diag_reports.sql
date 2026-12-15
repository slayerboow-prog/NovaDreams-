-- Informes de recargas del navegador (diagnóstico). Solo los escribe la función "cups"
-- (clave de servicio); sin políticas: nadie más puede leerlos ni escribirlos.
create table if not exists public.diag_reports (
  id bigserial primary key,
  profile_id uuid references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  data jsonb not null default '{}'::jsonb
);
create index if not exists diag_reports_profile_idx on public.diag_reports (profile_id, created_at desc);
alter table public.diag_reports enable row level security;
