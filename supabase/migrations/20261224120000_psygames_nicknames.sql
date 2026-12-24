-- Свои ники игроков PsyGames и бронь ODV999 (задача 0bcb1141, решение Дениса 24.12.2026).
-- Имя по-прежнему выдаёт psygames_anon_name: сначала закреплённый ник, иначе прежнее имя из player_id.
-- Клиент ники не пишет: таблица закрыта от anon и authenticated. player_id в этот файл не заносить.
-- ОТКАТ: вернуть psygames_anon_name к телу psygames_generated_name (language sql immutable, security invoker),
--        затем drop function psygames_generated_name(text); drop table psygames_nicknames;
begin;

create table public.psygames_nicknames (
  nick text not null check (nick ~ '^[A-Za-z0-9_]{3,20}$'),
  player_id text unique,            -- null: ник забронирован, к игроку ещё не привязан
  created_at timestamptz not null default now()
);
create unique index psygames_nicknames_nick_ci on public.psygames_nicknames (lower(nick));
alter table public.psygames_nicknames enable row level security;
revoke all on public.psygames_nicknames from public, anon, authenticated;

create function public.psygames_generated_name(p_player_id text)
returns text language sql immutable set search_path to 'pg_catalog' as $function$
  select (array['Swift','Sharp','Bright','Calm','Bold','Quiet','Quick','Steady','Keen','Sunny'])
           [1 + (('x' || substr(md5(p_player_id),1,8))::bit(32)::bigint % 10)]
    || '_' || (array['Fox','Owl','Hawk','Wolf','Lynx','Falcon','Otter','Raven','Puma','Heron'])
           [1 + (('x' || substr(md5(p_player_id),9,8))::bit(32)::bigint % 10)]
    || '_' || lpad((('x' || substr(md5(p_player_id),17,8))::bit(32)::bigint % 10000)::text, 4, '0');
$function$;
revoke all on function public.psygames_generated_name(text) from public, anon, authenticated;

create or replace function public.psygames_anon_name(p_player_id text)
returns text language sql stable security definer set search_path to 'public' as $function$
  select coalesce((select n.nick from psygames_nicknames n where n.player_id = p_player_id),
                  psygames_generated_name(p_player_id));
$function$;

insert into public.psygames_nicknames (nick) values ('ODV999');

commit;
