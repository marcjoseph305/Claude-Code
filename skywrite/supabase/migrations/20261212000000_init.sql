-- Skywrite MVP schema: profiles, private groups, geo-anchored sky messages.
-- Visibility model: a message is visible only to members of its group, until it expires,
-- and never from an author the viewer has blocked. All of this is enforced with RLS,
-- so the iOS client can query tables/RPCs directly with the user's JWT.

create schema if not exists extensions;
create extension if not exists postgis with schema extensions;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  handle        text not null unique check (handle ~ '^[a-z0-9_]{3,20}$'),
  display_name  text check (char_length(display_name) <= 40),
  created_at    timestamptz not null default now()
);

-- Private per-user data. Only the owner can read/write it.
-- We store a SHA-256 of the E.164 phone number, never the number itself.
create table public.profile_private (
  id            uuid primary key references public.profiles (id) on delete cascade,
  phone_sha256  text check (phone_sha256 ~ '^[0-9a-f]{64}$'),
  updated_at    timestamptz not null default now()
);
create index profile_private_phone_idx on public.profile_private (phone_sha256);

create table public.groups (
  id           uuid primary key default gen_random_uuid(),
  name         text not null check (char_length(btrim(name)) between 1 and 60),
  owner_id     uuid not null references public.profiles (id) on delete cascade,
  invite_code  text not null unique check (invite_code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  created_at   timestamptz not null default now()
);

create table public.group_members (
  group_id   uuid not null references public.groups (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  role       text not null default 'member' check (role in ('owner', 'member')),
  joined_at  timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index group_members_user_idx on public.group_members (user_id);

create table public.messages (
  id           uuid primary key default gen_random_uuid(),
  group_id     uuid not null references public.groups (id) on delete cascade,
  author_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body         text not null check (char_length(btrim(body)) between 1 and 60),
  style        text not null default 'neon' check (style in ('neon', 'smoke', 'banner')),
  -- Ground point the message floats above (WGS84).
  location     extensions.geography(point, 4326) not null,
  -- Height above terrain at that point; rendered with an ARCore terrain anchor.
  height_m     real not null check (height_m between 10 and 100),
  -- 'billboard' = always turns to face the viewer (default); 'fixed' = faces heading_deg.
  facing_mode  text not null default 'billboard' check (facing_mode in ('billboard', 'fixed')),
  heading_deg  real check (heading_deg >= 0 and heading_deg < 360),
  expires_at   timestamptz,            -- null = permanent
  created_at   timestamptz not null default now(),
  constraint heading_matches_mode check ((facing_mode = 'fixed') = (heading_deg is not null))
);
create index messages_location_idx on public.messages using gist (location);
create index messages_group_idx on public.messages (group_id, created_at desc);
create index messages_expires_idx on public.messages (expires_at) where expires_at is not null;

create table public.blocks (
  blocker_id  uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create table public.reports (
  id           uuid primary key default gen_random_uuid(),
  message_id   uuid not null references public.messages (id) on delete cascade,
  reporter_id  uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  reason       text not null check (reason in ('harassment', 'hate', 'sexual', 'spam', 'privacy', 'other')),
  details      text check (char_length(details) <= 500),
  created_at   timestamptz not null default now(),
  unique (message_id, reporter_id)
);

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create function public.is_group_member(p_group_id uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = auth.uid()
  );
$$;

create function public.is_group_owner(p_group_id uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.groups where id = p_group_id and owner_id = auth.uid()
  );
$$;

-- 6 chars, no ambiguous characters (0/O, 1/I). ~1e9 codes.
create function public.gen_invite_code()
returns text
language plpgsql volatile
as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text := '';
begin
  for i in 1..6 loop
    code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
  end loop;
  return code;
end;
$$;

-- Create a profile for every new auth user. Handle can be changed later.
create function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = public
as $$
declare
  base text := 'user_' || right(replace(new.id::text, '-', ''), 10);
begin
  begin
    insert into public.profiles (id, handle) values (new.id, base);
  exception when unique_violation then
    insert into public.profiles (id, handle)
    values (new.id, left(base, 15) || substr(md5(random()::text), 1, 5));
  end;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Abuse guard: at most 30 messages per author per hour.
create function public.enforce_message_rate_limit()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if (select count(*) from public.messages
      where author_id = new.author_id and created_at > now() - interval '1 hour') >= 30 then
    raise exception 'rate_limited: too many messages, try again later' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger messages_rate_limit
  before insert on public.messages
  for each row execute function public.enforce_message_rate_limit();

-- ---------------------------------------------------------------------------
-- RPCs (called from the app)
-- ---------------------------------------------------------------------------

create function public.create_group(p_name text)
returns public.groups
language plpgsql security definer set search_path = public
as $$
declare
  g public.groups;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  loop
    begin
      insert into public.groups (name, owner_id, invite_code)
      values (btrim(p_name), auth.uid(), public.gen_invite_code())
      returning * into g;
      exit;
    exception when unique_violation then
      -- invite code collision; retry
    end;
  end loop;
  insert into public.group_members (group_id, user_id, role) values (g.id, auth.uid(), 'owner');
  return g;
end;
$$;

-- Accepts "K7Q-2MX", "k7q2mx", or a full invite URL ending in the code.
create function public.join_group(p_code text)
returns public.groups
language plpgsql security definer set search_path = public
as $$
declare
  normalized text := upper(regexp_replace(p_code, '[^A-Za-z0-9]', '', 'g'));
  g public.groups;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  normalized := right(normalized, 6);
  select * into g from public.groups where invite_code = normalized;
  if not found then raise exception 'invalid_invite_code' using errcode = 'P0002'; end if;
  insert into public.group_members (group_id, user_id) values (g.id, auth.uid())
  on conflict do nothing;
  return g;
end;
$$;

-- Leaving as owner hands the group to the longest-standing member, or deletes it if empty.
create function public.leave_group(p_group_id uuid)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  next_owner uuid;
begin
  delete from public.group_members where group_id = p_group_id and user_id = auth.uid();
  if exists (select 1 from public.groups where id = p_group_id and owner_id = auth.uid()) then
    select user_id into next_owner from public.group_members
    where group_id = p_group_id order by joined_at limit 1;
    if next_owner is null then
      delete from public.groups where id = p_group_id;
    else
      update public.groups set owner_id = next_owner where id = p_group_id;
      update public.group_members set role = 'owner'
      where group_id = p_group_id and user_id = next_owner;
    end if;
  end if;
end;
$$;

create function public.rotate_invite_code(p_group_id uuid)
returns text
language plpgsql security definer set search_path = public
as $$
declare
  code text;
begin
  if not public.is_group_owner(p_group_id) then raise exception 'not_group_owner'; end if;
  loop
    begin
      update public.groups set invite_code = public.gen_invite_code()
      where id = p_group_id returning invite_code into code;
      exit;
    exception when unique_violation then
    end;
  end loop;
  return code;
end;
$$;

-- Runs as the caller, so RLS on messages decides what can be posted.
create function public.post_message(
  p_group_id     uuid,
  p_body         text,
  p_style        text,
  p_lat          double precision,
  p_lng          double precision,
  p_height_m     real,
  p_facing_mode  text default 'billboard',
  p_heading_deg  real default null,
  p_expires_in   text default '7d'      -- '24h' | '7d' | '30d' | 'permanent'
)
returns uuid
language plpgsql security invoker set search_path = public, extensions
as $$
declare
  new_id uuid;
  exp timestamptz;
begin
  exp := case p_expires_in
    when '24h' then now() + interval '24 hours'
    when '7d'  then now() + interval '7 days'
    when '30d' then now() + interval '30 days'
    when 'permanent' then null
    else null
  end;
  if p_expires_in not in ('24h', '7d', '30d', 'permanent') then
    raise exception 'invalid_expiry';
  end if;
  insert into public.messages
    (group_id, author_id, body, style, location, height_m, facing_mode, heading_deg, expires_at)
  values
    (p_group_id, auth.uid(), btrim(p_body), p_style,
     st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography,
     p_height_m, p_facing_mode,
     case when p_facing_mode = 'fixed' then p_heading_deg else null end,
     exp)
  returning id into new_id;
  return new_id;
end;
$$;

-- Messages around a point, nearest first. RLS filters membership, expiry and blocks.
create function public.nearby_messages(
  p_lat       double precision,
  p_lng       double precision,
  p_radius_m  double precision default 500,
  p_group_id  uuid default null
)
returns table (
  id            uuid,
  group_id      uuid,
  group_name    text,
  author_id     uuid,
  author_handle text,
  body          text,
  style         text,
  lat           double precision,
  lng           double precision,
  height_m      real,
  facing_mode   text,
  heading_deg   real,
  expires_at    timestamptz,
  created_at    timestamptz,
  distance_m    double precision
)
language sql stable security invoker set search_path = public, extensions
as $$
  with here as (
    select st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography as pt
  )
  select m.id, m.group_id, g.name, m.author_id, p.handle, m.body, m.style,
         st_y(m.location::geometry), st_x(m.location::geometry),
         m.height_m, m.facing_mode, m.heading_deg, m.expires_at, m.created_at,
         st_distance(m.location, here.pt)
  from public.messages m
  join public.groups g on g.id = m.group_id
  join public.profiles p on p.id = m.author_id
  cross join here
  where st_dwithin(m.location, here.pt, least(greatest(p_radius_m, 10), 2000))
    and (p_group_id is null or m.group_id = p_group_id)
  order by st_distance(m.location, here.pt)
  limit 200;
$$;

-- Contact matching: client sends SHA-256 hashes of E.164 numbers from the address book.
create function public.find_friends(p_phone_hashes text[])
returns table (id uuid, handle text, display_name text)
language sql stable security definer set search_path = public
as $$
  select p.id, p.handle, p.display_name
  from public.profile_private pp
  join public.profiles p on p.id = pp.id
  where pp.phone_sha256 = any (p_phone_hashes[1:500])
    and p.id <> auth.uid();
$$;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------

alter table public.profiles        enable row level security;
alter table public.profile_private enable row level security;
alter table public.groups          enable row level security;
alter table public.group_members   enable row level security;
alter table public.messages        enable row level security;
alter table public.blocks          enable row level security;
alter table public.reports         enable row level security;

create policy profiles_read on public.profiles
  for select to authenticated using (true);
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

create policy profile_private_own on public.profile_private
  for all to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Groups are created/joined via RPC only (no insert policy).
create policy groups_read_member on public.groups
  for select to authenticated using (public.is_group_member(id));
create policy groups_update_owner on public.groups
  for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy groups_delete_owner on public.groups
  for delete to authenticated using (owner_id = auth.uid());

create policy members_read on public.group_members
  for select to authenticated using (public.is_group_member(group_id));
create policy members_remove on public.group_members
  for delete to authenticated
  using (public.is_group_owner(group_id) and user_id <> auth.uid());

create policy messages_read on public.messages
  for select to authenticated
  using (
    public.is_group_member(group_id)
    and (expires_at is null or expires_at > now())
    and not exists (
      select 1 from public.blocks b
      where b.blocker_id = auth.uid() and b.blocked_id = messages.author_id
    )
  );
create policy messages_insert on public.messages
  for insert to authenticated
  with check (author_id = auth.uid() and public.is_group_member(group_id));
create policy messages_delete on public.messages
  for delete to authenticated
  using (author_id = auth.uid() or public.is_group_owner(group_id));

create policy blocks_own on public.blocks
  for all to authenticated using (blocker_id = auth.uid()) with check (blocker_id = auth.uid());

-- You can only report a message you can see.
create policy reports_insert on public.reports
  for insert to authenticated
  with check (
    reporter_id = auth.uid()
    and exists (select 1 from public.messages m where m.id = message_id)
  );

-- ---------------------------------------------------------------------------
-- Privileges: nothing for anon; authenticated goes through RLS.
-- ---------------------------------------------------------------------------

revoke all on all tables in schema public from anon;
revoke execute on all functions in schema public from public, anon;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.profile_private to authenticated;
grant select, update, delete on public.groups to authenticated;
grant select, delete on public.group_members to authenticated;
grant select, insert, delete on public.messages to authenticated;
grant select, insert, delete on public.blocks to authenticated;
grant insert on public.reports to authenticated;
grant execute on function
  public.create_group(text),
  public.join_group(text),
  public.leave_group(uuid),
  public.rotate_invite_code(uuid),
  public.post_message(uuid, text, text, double precision, double precision, real, text, real, text),
  public.nearby_messages(double precision, double precision, double precision, uuid),
  public.find_friends(text[]),
  public.is_group_member(uuid),
  public.is_group_owner(uuid)
to authenticated;

-- ---------------------------------------------------------------------------
-- Expiry cleanup (RLS already hides expired rows; this reclaims storage).
-- pg_cron is available on Supabase; skipped silently where it is not.
-- ---------------------------------------------------------------------------

do $$
begin
  create extension if not exists pg_cron;
  perform cron.schedule(
    'skywrite-purge-expired', '17 * * * *',
    $cron$delete from public.messages where expires_at < now() - interval '1 day'$cron$
  );
exception when others then
  raise notice 'pg_cron unavailable; schedule expiry purge separately';
end;
$$;
