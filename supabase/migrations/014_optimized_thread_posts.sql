-- Migration: Optimized thread posts query with usernames
-- Returns posts with usernames in a single query for better performance

CREATE OR REPLACE FUNCTION get_thread_posts_with_usernames(p_thread_id UUID)
RETURNS TABLE (
  id UUID,
  thread_id UUID,
  parent_post_id UUID,
  content TEXT,
  anon_hash TEXT,
  tripcode TEXT,
  user_id UUID,
  username TEXT,
  upvote_count INTEGER,
  reply_count INTEGER,
  depth INTEGER,
  is_reported BOOLEAN,
  created_at TIMESTAMPTZ
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id,
    p.thread_id,
    p.parent_post_id,
    p.content,
    p.anon_hash,
    p.tripcode,
    p.user_id,
    CASE 
      WHEN u.show_username = TRUE THEN u.username
      ELSE NULL
    END AS username,
    p.upvote_count,
    p.reply_count,
    p.depth,
    p.is_reported,
    p.created_at
  FROM posts p
  LEFT JOIN users u ON p.user_id = u.id
  WHERE p.thread_id = p_thread_id AND p.is_hidden = FALSE
  ORDER BY p.created_at ASC;
END;
$$ LANGUAGE plpgsql;

-- Grant
GRANT EXECUTE ON FUNCTION get_thread_posts_with_usernames(UUID) TO authenticated, anon;
