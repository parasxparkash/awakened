-- Migration: Add combined popular threads RPC for better performance
-- This reduces 2 API calls to 1 for the Popular tab

DROP FUNCTION IF EXISTS get_popular_threads_with_meta(INTEGER, INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION get_popular_threads_with_meta(
  lim INTEGER DEFAULT 20,
  off INTEGER DEFAULT 0,
  time_window_days INTEGER DEFAULT 30
)
RETURNS JSON AS $$
DECLARE
  feed_data JSON;
  total_count INTEGER;
BEGIN
  -- Get total count
  SELECT COUNT(*) INTO total_count
  FROM posts p
  WHERE p.is_hidden = FALSE 
    AND p.parent_post_id IS NULL
    AND p.created_at > NOW() - (time_window_days || ' days')::INTERVAL;
  
  -- Get feed data with popularity score
  SELECT json_agg(row_to_json(feed_row)) INTO feed_data
  FROM (
    SELECT 
      p.id,
      p.thread_id,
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
      END AS username,
      (p.upvote_count + (p.reply_count * 2))::NUMERIC * 
      (1.0 / (1.0 + EXTRACT(EPOCH FROM (NOW() - p.created_at)) / 86400.0 / 7.0)) AS popularity_score
    FROM posts p
    JOIN threads t ON p.thread_id = t.id
    JOIN boards b ON t.board_id = b.id
    LEFT JOIN users u ON p.user_id = u.id
    WHERE p.is_hidden = FALSE 
      AND p.parent_post_id IS NULL
      AND p.created_at > NOW() - (time_window_days || ' days')::INTERVAL
    ORDER BY popularity_score DESC
    LIMIT lim
    OFFSET off
  ) feed_row;
  
  RETURN json_build_object(
    'feed', COALESCE(feed_data, '[]'::JSON),
    'total_count', total_count
  );
END;
$$ LANGUAGE plpgsql;
