-- Behavioural tests for groups, messages and RLS. Run with: ./supabase/tests/run_local.sh
\set ON_ERROR_STOP on
\o /dev/null
grant usage on schema extensions to authenticated;

-- Three users: alice (group owner), bob (member), eve (outsider).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-00000000000b'),
  ('00000000-0000-0000-0000-00000000000e');

create or replace function pg_temp.as_user(u text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', u)::text, false);
  execute 'set role authenticated';
end $$;
create or replace function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin
  if not coalesce(cond, false) then raise exception 'FAIL: %', msg; end if;
  raise notice 'ok - %', msg;
end $$;

-- Profiles auto-created
select pg_temp.assert((select count(*) from public.profiles) = 3, 'profile created per auth user');

-- Alice creates a group
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
create temp table t_group as select * from public.create_group('Ski Crew');
grant select on t_group to authenticated;
select pg_temp.assert((select invite_code ~ '^[A-HJ-NP-Z2-9]{6}$' from t_group), 'invite code generated');
select pg_temp.assert((select count(*) from public.group_members) = 1, 'owner is a member');

-- Direct inserts into groups are refused (RPC only)
do $$ begin
  insert into public.groups (name, owner_id, invite_code) values ('x', auth.uid(), 'ABCDEF');
  raise exception 'FAIL: direct group insert allowed';
exception when insufficient_privilege then raise notice 'ok - direct group insert refused';
end $$;

-- Alice posts a billboard message and a fixed one (Denver, Wash Park)
select pg_temp.assert(public.post_message((select id from t_group), 'Pow day. First chair 8am.', 'banner',
  39.7003, -104.9690, 40, 'billboard', null, '7d') is not null, 'post billboard message');
select pg_temp.assert(public.post_message((select id from t_group), 'Look up', 'neon',
  39.7010, -104.9690, 70, 'fixed', 200, 'permanent') is not null, 'post fixed message');

-- Billboard ignores a stray heading; fixed requires one
select pg_temp.assert((select heading_deg is null from public.messages where facing_mode = 'billboard'), 'billboard stores no heading');
do $$ begin
  perform public.post_message((select id from t_group), 'bad', 'neon', 39.7, -104.97, 40, 'fixed', null, '7d');
  raise exception 'FAIL: fixed without heading allowed';
exception when check_violation then raise notice 'ok - fixed facing requires heading';
end $$;
-- Height bounds
do $$ begin
  perform public.post_message((select id from t_group), 'too high', 'neon', 39.7, -104.97, 500, 'billboard', null, '7d');
  raise exception 'FAIL: height 500 allowed';
exception when check_violation then raise notice 'ok - height limited to 10..100 m';
end $$;

-- Eve (outsider) sees nothing and cannot post into the group
select pg_temp.as_user('00000000-0000-0000-0000-00000000000e');
select pg_temp.assert((select count(*) from public.nearby_messages(39.7003, -104.9690, 500)) = 0, 'outsider sees no messages');
select pg_temp.assert((select count(*) from public.groups) = 0, 'outsider cannot see group');
do $$ begin
  perform public.post_message((select id from t_group), 'intrude', 'neon', 39.7, -104.97, 40, 'billboard', null, '7d');
  raise exception 'FAIL: outsider posted';
exception when insufficient_privilege then raise notice 'ok - outsider cannot post';
end $$;

-- Bob joins with a messy code format and sees messages, nearest first
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select public.join_group(lower(substr(invite_code,1,3)) || '-' || lower(substr(invite_code,4))) from t_group;
select pg_temp.assert((select count(*) from public.nearby_messages(39.7003, -104.9690, 500)) = 2, 'member sees both messages');
select pg_temp.assert((select body from public.nearby_messages(39.7003, -104.9690, 500) limit 1) = 'Pow day. First chair 8am.', 'nearest first');
select pg_temp.assert((select round(distance_m) between 70 and 85 from public.nearby_messages(39.7003, -104.9690, 500) where body = 'Look up'), 'distance ~78 m');
select pg_temp.assert((select count(*) from public.nearby_messages(39.7003, -104.9690, 50)) = 1, 'radius filter');
select pg_temp.assert((select author_handle like 'user_%' from public.nearby_messages(39.7003, -104.9690, 500) limit 1), 'author handle returned');

-- Bob cannot delete alice's message; blocking alice hides her messages
delete from public.messages;
select pg_temp.assert((select count(*) from public.nearby_messages(39.7003, -104.9690, 500)) = 2, 'member cannot delete others messages');
insert into public.blocks (blocked_id) values ('00000000-0000-0000-0000-00000000000a');
select pg_temp.assert((select count(*) from public.nearby_messages(39.7003, -104.9690, 500)) = 0, 'blocked author hidden');
delete from public.blocks;

-- Report a visible message
insert into public.reports (message_id, reason) select id, 'spam' from public.messages limit 1;
select pg_temp.assert(true, 'member can report visible message');

-- Expired messages disappear
reset role;
update public.messages set expires_at = now() - interval '1 minute' where body = 'Look up';
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select pg_temp.assert((select count(*) from public.nearby_messages(39.7003, -104.9690, 500)) = 1, 'expired message hidden');

-- Owner leaves: ownership passes to bob
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select public.leave_group((select id from t_group));
reset role;
select pg_temp.assert((select owner_id from public.groups) = '00000000-0000-0000-0000-00000000000b', 'ownership transferred on leave');

-- Rate limit: 30/hour
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
do $$ declare i int; begin
  for i in 1..30 loop
    perform public.post_message((select id from t_group), 'spam ' || i, 'smoke', 39.7, -104.97, 20, 'billboard', null, '24h');
  end loop;
  begin
    perform public.post_message((select id from t_group), 'one too many', 'smoke', 39.7, -104.97, 20, 'billboard', null, '24h');
    raise exception 'FAIL: rate limit not enforced';
  exception when raise_exception then
    if sqlerrm like 'FAIL%' then raise; end if;
    raise notice 'ok - rate limit enforced';
  end;
end $$;

-- Anon gets nothing
reset role;
set role anon;
do $$ begin
  perform 1 from public.messages;
  raise exception 'FAIL: anon read messages';
exception when insufficient_privilege then raise notice 'ok - anon has no access';
end $$;
reset role;
\o
\echo ALL TESTS PASSED
