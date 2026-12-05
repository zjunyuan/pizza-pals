-- Pizza Pals family sync. Paste all of this into Supabase > SQL Editor > New query, then press Run.
-- Saves can only be read or written by someone who knows the exact family code.
-- Nobody can list the codes or read other families' saves.

create table if not exists public.pp_saves (
  code text primary key check (code ~ '^PZ-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$'),
  data jsonb not null,
  t bigint not null,
  updated_at timestamptz not null default now()
);
alter table public.pp_saves enable row level security;
revoke all on public.pp_saves from anon, authenticated;

create or replace function public.pp_get(p_code text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('data', data, 't', t) from pp_saves where code = p_code;
$$;

create or replace function public.pp_put(p_code text, p_data jsonb, p_t bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare cur bigint;
begin
  if p_code !~ '^PZ-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$' then raise exception 'bad code'; end if;
  if octet_length(p_data::text) > 200000 then raise exception 'save too big'; end if;
  insert into pp_saves (code, data, t) values (p_code, p_data, p_t)
  on conflict (code) do update set data = excluded.data, t = excluded.t, updated_at = now()
    where pp_saves.t < excluded.t;   -- the newer save wins
  select t into cur from pp_saves where code = p_code;
  return jsonb_build_object('t', cur);
end $$;

revoke all on function public.pp_get(text) from public;
revoke all on function public.pp_put(text, jsonb, bigint) from public;
grant execute on function public.pp_get(text) to anon;
grant execute on function public.pp_put(text, jsonb, bigint) to anon;
