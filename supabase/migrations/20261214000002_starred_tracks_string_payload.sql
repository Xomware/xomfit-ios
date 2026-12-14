-- iOS writes feed_items.payload as a JSON string holding the object, not as the object,
-- so payload->>'featuredTrackTitle' was null on every row and starred_tracks() returned
-- nothing (#541). Unwrap string payloads; objects pass through for when iOS is fixed.
create or replace function public.starred_tracks(p_secret text, p_email text, p_year int)
returns table (title text, artist text, source text, url text, starred_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  with posts as (
    select
      f.created_at,
      case jsonb_typeof(f.payload)
        when 'string' then (f.payload #>> '{}')::jsonb
        else f.payload
      end as p
    from public.feed_items f
    join auth.users u on u.id = f.user_id
    where exists (
        select 1 from vault.decrypted_secrets s
        where s.name = 'xomify_starred_tracks' and s.decrypted_secret = p_secret
      )
      and lower(u.email) = lower(p_email)
      and f.activity_type = 'workout'
      and f.created_at >= make_date(p_year, 1, 1)
      and f.created_at < make_date(p_year + 1, 1, 1)
  )
  select
    p->>'featuredTrackTitle',
    p->>'featuredTrackArtist',
    p->>'featuredTrackSource',
    p->>'featuredTrackURL',
    created_at
  from posts
  where p->>'featuredTrackTitle' is not null
  order by created_at;
$$;
