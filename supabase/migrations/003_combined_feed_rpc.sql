-- Migration: Add combined feed fetch RPC for better performance
-- This reduces 3-4 API calls to 1 for authenticated user feed loading

CREATE OR REPLACE FUNCTION get_user_feed_with_meta(
  uid UUID, 
  lim INTEGER DEFAULT 20, 
  off INTEGER DEFAULT 0
)
RETURNS JSON AS $$
DECLARE
  result JSON;
  feed_data JSON;
  total_count INTEGER;
  sub_count INTEGER;
BEGIN
  -- Get subscription count
  SELECT COUNT(*)::INTEGER INTO sub_count
  FROM board_subscriptions WHERE user_id = uid;
  
  -- If no subscriptions, return early
  IF sub_count = 0 THEN
    RETURN json_build_object(
      'feed', '[]'::JSON,
      'total_count', 0,
      'has_subscriptions', FALSE
    );
  END IF;
  
  -- Get total count
  SELECT COUNT(*)::INTEGER INTO total_count
  FROM posts p
  JOIN threads t ON p.thread_id = t.id
  JOIN boards b ON t.board_id = b.id
  WHERE p.is_hidden = FALSE 
    AND p.parent_post_id IS NULL
    AND b.id IN (SELECT board_id FROM board_subscriptions WHERE user_id = uid);
  
  -- Get feed data
  SELECT json_agg(row_to_json(feed_row)) INTO feed_data
  FROM (
    SELECT 
      p.id,
      p.thread_id,
      p.parent_post_id,
      p.content,
      p.anon_hash,
      p.tripcode,
      p.user_id,
      p.upvote_count,
      p.reply_count,
      p.depth,
      p.created_at,
      t.title,
      b.slug AS board,
      CASE 
        WHEN u.show_username = TRUE THEN u.username
        ELSE NULL
      END AS username
    FROM posts p
    JOIN threads t ON p.thread_id = t.id
    JOIN boards b ON t.board_id = b.id
    LEFT JOIN users u ON p.user_id = u.id
    WHERE p.is_hidden = FALSE 
      AND p.parent_post_id IS NULL
      AND b.id IN (SELECT board_id FROM board_subscriptions WHERE user_id = uid)
    ORDER BY p.created_at DESC
    LIMIT lim
    OFFSET off
  ) feed_row;
  
  RETURN json_build_object(
    'feed', COALESCE(feed_data, '[]'::JSON),
    'total_count', total_count,
    'has_subscriptions', TRUE
  );
END;
$$ LANGUAGE plpgsql;
