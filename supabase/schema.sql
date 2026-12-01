-- Metamorfosis: datos colaborativos de los predios
create table if not exists public.predio_edits (
  predio_id text primary key,
  properties jsonb not null default '{}'::jsonb,
  geometry jsonb,
  annotations jsonb not null default '[]'::jsonb,
  optioned boolean not null default false,
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now()
);

alter table public.predio_edits enable row level security;
grant select on public.predio_edits to anon;
grant select, insert, update on public.predio_edits to authenticated;

-- Lectura publica: el mapa muestra las ediciones sin autenticarse
drop policy if exists "Public can read edits" on public.predio_edits;
create policy "Public can read edits"
  on public.predio_edits for select to anon
  using (true);

drop policy if exists "Authorized Metamorfosis users can read edits" on public.predio_edits;
create policy "Authorized Metamorfosis users can read edits"
  on public.predio_edits for select to authenticated
  using ((auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'));

drop policy if exists "Authorized Metamorfosis users can insert edits" on public.predio_edits;
create policy "Authorized Metamorfosis users can insert edits"
  on public.predio_edits for insert to authenticated
  with check ((auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'));

drop policy if exists "Authorized Metamorfosis users can update edits" on public.predio_edits;
create policy "Authorized Metamorfosis users can update edits"
  on public.predio_edits for update to authenticated
  using ((auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'))
  with check ((auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'));

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'predio_edits'
  ) then
    alter publication supabase_realtime add table public.predio_edits;
  end if;
end $$;

-- ============================================================
-- PDF por predio: bucket publico (lectura) y escritura solo autorizados
-- ============================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('predio-pdfs', 'predio-pdfs', true, 20971520, array['application/pdf'])
on conflict (id) do update
  set public = true, file_size_limit = 20971520, allowed_mime_types = array['application/pdf'];

drop policy if exists "Public can read predio pdfs" on storage.objects;
create policy "Public can read predio pdfs"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'predio-pdfs');

drop policy if exists "Authorized can upload predio pdfs" on storage.objects;
create policy "Authorized can upload predio pdfs"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'predio-pdfs' and (auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'));

drop policy if exists "Authorized can update predio pdfs" on storage.objects;
create policy "Authorized can update predio pdfs"
  on storage.objects for update to authenticated
  using (bucket_id = 'predio-pdfs' and (auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'));

drop policy if exists "Authorized can delete predio pdfs" on storage.objects;
create policy "Authorized can delete predio pdfs"
  on storage.objects for delete to authenticated
  using (bucket_id = 'predio-pdfs' and (auth.jwt() ->> 'email') in ('jorgeruiz@fcvcol.org', 'kellyorozco@fcvcol.org'));
