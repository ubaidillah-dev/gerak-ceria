-- Gerak Ceria · database Supabase
-- Satu akun (auth.users) = satu sekolah. Semua tabel dikunci RLS: sekolah hanya melihat datanya sendiri.

create table if not exists public.schools (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default '',
  teacher text not null default '',
  classes jsonb not null default '[]'::jsonb,   -- [{id,name}]
  cur text,                                       -- kelas terakhir dipilih
  pin text,                                       -- hash PIN guru (bukan PIN asli)
  settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.pupils (
  school_id uuid not null references public.schools(id) on delete cascade,
  cls text not null,
  name text not null check (char_length(name) between 1 and 40),
  created_at timestamptz not null default now(),
  primary key (school_id, cls, name)
);

create table if not exists public.moves (
  school_id uuid not null references public.schools(id) on delete cascade,
  id text not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (school_id, id)
);

create table if not exists public.scores (
  id uuid primary key,                            -- dibuat di aplikasi agar aman dikirim ulang
  school_id uuid not null references public.schools(id) on delete cascade,
  ts timestamptz not null,
  cls text,
  name text not null,
  move text not null,
  score smallint not null check (score between 0 and 100),
  tki smallint, tka smallint, kaki smallint
);
create index if not exists scores_school_ts on public.scores (school_id, ts desc);

alter table public.schools enable row level security;
alter table public.pupils  enable row level security;
alter table public.moves   enable row level security;
alter table public.scores  enable row level security;

drop policy if exists own_school on public.schools;
create policy own_school on public.schools for all to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists own_pupils on public.pupils;
create policy own_pupils on public.pupils for all to authenticated
  using (school_id = auth.uid()) with check (school_id = auth.uid());
drop policy if exists own_moves on public.moves;
create policy own_moves on public.moves for all to authenticated
  using (school_id = auth.uid()) with check (school_id = auth.uid());
drop policy if exists own_scores on public.scores;
create policy own_scores on public.scores for all to authenticated
  using (school_id = auth.uid()) with check (school_id = auth.uid());

-- baris sekolah dibuat otomatis begitu akun sekolah terdaftar
create or replace function public.new_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.schools (id, name) values (new.id, coalesce(new.raw_user_meta_data->>'school', ''))
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.new_school();

-- izin dasar untuk pengguna yang sudah masuk (RLS di atas tetap membatasi ke sekolahnya sendiri)
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.schools, public.pupils, public.moves, public.scores to authenticated;
revoke all on public.schools, public.pupils, public.moves, public.scores from anon;
