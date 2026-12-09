-- Adds granular permissions split out from 'Manage Shop' and assigns them to the Owner role.
-- Safe to run multiple times (deduplicates access array).

UPDATE public.permissions
SET access = ARRAY(
  SELECT DISTINCT elem
  FROM unnest(
    COALESCE(access, ARRAY[]::text[]) || ARRAY[
      'Manage Payment Methods',
      'Set Business Head Quarter',
      'Manage Subscription',
      'Set Closing Sales Time',
      'Toggle Use Item Images',
      'Manage Business Session Settings',
      'Open and Close Business'
    ]::text[]
  ) AS elem
  ORDER BY elem
)
WHERE LOWER(role) = 'owner';
