-- Starred workout tracks for Xomify's year-end workout playlist (#541).
--
-- Stars are read from feed_items.payload: workouts.featured_track_id was never
-- migrated before 2026-12, so the feed post is the only server-side copy of a
-- 2026 star.
--
-- Callable with the anon key, so the caller must also present the shared
-- secret stored in Vault as 'xomify_starred_tracks' (synced from Infisical by
-- .github/workflows/supabase-migrations.yml).
create or replace function public.starred_tracks(p_secret text, p_email text, p_year int)
returns table (title text, artist text, source text, url text, starred_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select
    f.payload->>'featuredTrackTitle',
    f.payload->>'featuredTrackArtist',
    f.payload->>'featuredTrackSource',
    f.payload->>'featuredTrackURL',
    f.created_at
  from public.feed_items f
  join auth.users u on u.id = f.user_id
  where exists (
      select 1 from vault.decrypted_secrets s
      where s.name = 'xomify_starred_tracks' and s.decrypted_secret = p_secret
    )
    and lower(u.email) = lower(p_email)
    and f.activity_type = 'workout'
    and f.payload->>'featuredTrackTitle' is not null
    and f.created_at >= make_date(p_year, 1, 1)
    and f.created_at < make_date(p_year + 1, 1, 1)
  order by f.created_at;
$$;

revoke all on function public.starred_tracks(text, text, int) from public;
grant execute on function public.starred_tracks(text, text, int) to anon;
