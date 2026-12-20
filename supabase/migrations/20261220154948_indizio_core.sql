-- INDIZIO Kernmodell
-- Ein Indizio ist ein verwaltetes "Ding" rund um Immobilien (Hausaushang, Schlüssel,
-- Parkplatz, Ansprechpartner ...). Es hat eine eindeutige ID (uuid) und einen kurzen,
-- druckbaren Scan-Code (für den QR-Code).
--
-- Rollen pro Indizio (indizio_members):
--   author  : hat das Indizio angelegt, darf alles inkl. Mitglieder verwalten und löschen
--   manager : darf Inhalte bearbeiten und Nutzer (Rolle "user") hinzufügen/entfernen
--   user    : darf lesen, auch wenn das Indizio nur für Mitglieder sichtbar ist
-- Globale Rollen aus public.user_roles ('admin', 'owner') dürfen weiterhin alles.
--
-- Die bestehenden Tabellen (locations, signage_items, signs, ...) bleiben unverändert.
-- Ein Indizio kann optional einer bestehenden location zugeordnet werden.

-- ---------------------------------------------------------------------------
-- Typen
-- ---------------------------------------------------------------------------
create type public.indizio_role as enum ('author', 'manager', 'user');
create type public.indizio_visibility as enum ('public', 'members');
create type public.indizio_type as enum (
  'house_notice', 'key', 'parking', 'contact_person', 'info', 'other'
);

-- ---------------------------------------------------------------------------
-- Scan-Code: 8 Zeichen, ohne verwechselbare Zeichen (0/O, 1/I/L)
-- ---------------------------------------------------------------------------
create or replace function public.generate_indizio_code()
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  result text;
begin
  loop
    result := '';
    for i in 1..8 loop
      result := result || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from public.indizios where code = result);
  end loop;
  return result;
end;
$$;

-- ---------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------
create table public.indizios (
  id           uuid primary key default gen_random_uuid(),
  code         text not null unique,
  type         public.indizio_type not null default 'info',
  title        text not null check (char_length(title) between 1 and 200),
  summary      text,
  -- Freier Inhalt als Blöcke, z. B. [{"kind":"text","text":"..."},
  -- {"kind":"contact","name":"...","phone":"..."}]
  content      jsonb not null default '[]'::jsonb check (jsonb_typeof(content) = 'array'),
  location_id  uuid references public.locations(id) on delete set null,
  visibility   public.indizio_visibility not null default 'public',
  is_published boolean not null default false,
  created_by   uuid not null default auth.uid() references auth.users(id),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  updated_by   uuid references auth.users(id)
);

alter table public.indizios
  alter column code set default public.generate_indizio_code();

create index indizios_location_id_idx on public.indizios(location_id);
create index indizios_created_by_idx on public.indizios(created_by);

create table public.indizio_members (
  indizio_id uuid not null references public.indizios(id) on delete cascade,
  user_id    uuid not null references auth.users(id) on delete cascade,
  role       public.indizio_role not null,
  added_by   uuid references auth.users(id),
  added_at   timestamptz not null default now(),
  primary key (indizio_id, user_id)
);

create index indizio_members_user_id_idx on public.indizio_members(user_id);

-- ---------------------------------------------------------------------------
-- Hilfsfunktionen (security definer, damit RLS-Policies nicht rekursiv werden)
-- ---------------------------------------------------------------------------
create or replace function public.is_global_admin(_user_id uuid default auth.uid())
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select _user_id is not null and (
    public.has_role(_user_id, 'admin'::public.app_role)
    or public.has_role(_user_id, 'owner'::public.app_role)
  );
$$;

create or replace function public.indizio_role_of(_indizio_id uuid, _user_id uuid default auth.uid())
returns public.indizio_role
language sql
stable
security definer
set search_path = public
as $$
  select role from public.indizio_members
  where indizio_id = _indizio_id and user_id = _user_id;
$$;

create or replace function public.can_read_indizio(_indizio_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_global_admin()
      or public.indizio_role_of(_indizio_id) is not null;
$$;

create or replace function public.can_edit_indizio(_indizio_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_global_admin()
      or coalesce(public.indizio_role_of(_indizio_id) in ('author', 'manager'), false);
$$;

create or replace function public.is_indizio_author(_indizio_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_global_admin()
      or coalesce(public.indizio_role_of(_indizio_id) = 'author', false);
$$;

-- ---------------------------------------------------------------------------
-- Trigger
-- ---------------------------------------------------------------------------
-- Ersteller wird automatisch Autor
create or replace function public.handle_new_indizio()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.indizio_members (indizio_id, user_id, role, added_by)
  values (new.id, new.created_by, 'author', new.created_by);
  return new;
end;
$$;

create trigger on_indizio_created
  after insert on public.indizios
  for each row execute function public.handle_new_indizio();

-- updated_at / updated_by pflegen; code und created_by sind unveränderlich
create or replace function public.touch_indizio()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  new.code := old.code;
  new.created_by := old.created_by;
  return new;
end;
$$;

create trigger indizios_touch
  before update on public.indizios
  for each row execute function public.touch_indizio();

-- Ein Indizio behält immer mindestens einen Autor
create or replace function public.keep_last_author()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if old.role = 'author'
     and (tg_op = 'DELETE' or new.role <> 'author')
     and exists (select 1 from public.indizios where id = old.indizio_id)
     and not exists (
       select 1 from public.indizio_members
       where indizio_id = old.indizio_id and role = 'author' and user_id <> old.user_id
     ) then
    raise exception 'Ein Indizio braucht mindestens einen Autor';
  end if;
  return coalesce(new, old);
end;
$$;

create trigger indizio_members_keep_author
  before update or delete on public.indizio_members
  for each row execute function public.keep_last_author();

-- ---------------------------------------------------------------------------
-- RLS: indizios
-- Öffentliches Lesen läuft NICHT über die Tabelle, sondern über
-- get_indizio_by_code(), damit niemand alle Indizios auflisten kann.
-- ---------------------------------------------------------------------------
alter table public.indizios enable row level security;

create policy "Mitglieder lesen ihre Indizios"
  on public.indizios for select to authenticated
  using (created_by = auth.uid() or public.can_read_indizio(id));

create policy "Angemeldete legen Indizios an"
  on public.indizios for insert to authenticated
  with check (created_by = auth.uid());

create policy "Autor und Manager bearbeiten"
  on public.indizios for update to authenticated
  using (public.can_edit_indizio(id))
  with check (public.can_edit_indizio(id));

create policy "Autor löscht"
  on public.indizios for delete to authenticated
  using (public.is_indizio_author(id));

-- ---------------------------------------------------------------------------
-- RLS: indizio_members
-- ---------------------------------------------------------------------------
alter table public.indizio_members enable row level security;

create policy "Mitglieder sehen Mitglieder"
  on public.indizio_members for select to authenticated
  using (public.can_read_indizio(indizio_id));

-- Autor: jede Rolle; Manager: nur Rolle "user"
create policy "Autor/Manager fügen Mitglieder hinzu"
  on public.indizio_members for insert to authenticated
  with check (
    public.is_indizio_author(indizio_id)
    or (role = 'user' and public.can_edit_indizio(indizio_id))
  );

create policy "Autor ändert Rollen"
  on public.indizio_members for update to authenticated
  using (public.is_indizio_author(indizio_id))
  with check (public.is_indizio_author(indizio_id));

create policy "Autor/Manager entfernen Mitglieder"
  on public.indizio_members for delete to authenticated
  using (
    public.is_indizio_author(indizio_id)
    or (role = 'user' and public.can_edit_indizio(indizio_id))
    or (user_id = auth.uid() and role <> 'author')
  );

-- ---------------------------------------------------------------------------
-- RPC: Scan per Code (auch ohne Anmeldung)
-- Liefert öffentliche + veröffentlichte Indizios an alle; nur-Mitglieder-Indizios
-- und Entwürfe nur an Mitglieder.
-- ---------------------------------------------------------------------------
create or replace function public.get_indizio_by_code(_code text)
returns table (
  id uuid,
  code text,
  type public.indizio_type,
  title text,
  summary text,
  content jsonb,
  location_name text,
  location_address text,
  visibility public.indizio_visibility,
  is_published boolean,
  updated_at timestamptz,
  my_role public.indizio_role,
  can_edit boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select i.id, i.code, i.type, i.title, i.summary, i.content,
         l.name, l.address, i.visibility, i.is_published, i.updated_at,
         public.indizio_role_of(i.id),
         public.can_edit_indizio(i.id)
  from public.indizios i
  left join public.locations l on l.id = i.location_id
  where i.code = upper(trim(_code))
    and (
      (i.visibility = 'public' and i.is_published)
      or public.can_read_indizio(i.id)
    );
$$;

-- ---------------------------------------------------------------------------
-- RPC: Mitglied per E-Mail hinzufügen (Rechte wie Insert-Policy)
-- ---------------------------------------------------------------------------
create or replace function public.add_indizio_member(
  _indizio_id uuid, _email text, _role public.indizio_role
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  _user_id uuid;
begin
  if not (public.is_indizio_author(_indizio_id)
          or (_role = 'user' and public.can_edit_indizio(_indizio_id))) then
    raise exception 'Keine Berechtigung' using errcode = '42501';
  end if;

  select p.user_id into _user_id
  from public.profiles p
  where lower(p.email) = lower(trim(_email));

  if _user_id is null then
    raise exception 'Kein Konto mit dieser E-Mail gefunden' using errcode = 'P0002';
  end if;

  insert into public.indizio_members (indizio_id, user_id, role, added_by)
  values (_indizio_id, _user_id, _role, auth.uid())
  on conflict (indizio_id, user_id) do update set role = excluded.role
  where public.is_indizio_author(_indizio_id);
end;
$$;

-- Mitgliederliste mit E-Mail/Name (profiles ist sonst nur für einen selbst lesbar)
create or replace function public.list_indizio_members(_indizio_id uuid)
returns table (user_id uuid, role public.indizio_role, email text, full_name text, added_at timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select m.user_id, m.role, p.email, p.full_name, m.added_at
  from public.indizio_members m
  left join public.profiles p on p.user_id = m.user_id
  where m.indizio_id = _indizio_id
    and public.can_read_indizio(_indizio_id)
  order by m.role, p.email;
$$;

-- ---------------------------------------------------------------------------
-- Rechte
-- ---------------------------------------------------------------------------
revoke all on function public.generate_indizio_code() from public, anon;
grant execute on function public.generate_indizio_code() to authenticated;
revoke all on function public.add_indizio_member(uuid, text, public.indizio_role) from public, anon;
revoke all on function public.list_indizio_members(uuid) from public, anon;
grant execute on function public.add_indizio_member(uuid, text, public.indizio_role) to authenticated;
grant execute on function public.list_indizio_members(uuid) to authenticated;
grant execute on function public.get_indizio_by_code(text) to anon, authenticated;

revoke all on public.indizios, public.indizio_members from anon;
grant select, insert, update, delete on public.indizios, public.indizio_members to authenticated;
