-- Add pagination support for user feed

-- Get feed for a user with pagination (posts from subscribed communities only)
CREATE OR REPLACE FUNCTION get_user_feed_paginated(uid UUID, lim INTEGER DEFAULT 20, off INTEGER DEFAULT 0)
RETURNS TABLE (
  id UUID,
  thread_id UUID,
  parent_post_id UUID,
  content TEXT,
  anon_hash TEXT,
  tripcode TEXT,
  user_id UUID,
  upvote_count INTEGER,
  reply_count INTEGER,
  depth INTEGER,
  created_at TIMESTAMPTZ,
  title TEXT,
  board TEXT,
  username TEXT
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
    p.upvote_count,
    p.reply_count,
    p.depth,
    p.created_at,
    t.title,
    b.slug as board,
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
    AND b.id IN (
      SELECT board_id FROM board_subscriptions WHERE user_id = uid
    )
  ORDER BY p.created_at DESC
  LIMIT lim
  OFFSET off;
END;
$$ LANGUAGE plpgsql;

-- Get total count of posts in user's subscribed communities
CREATE OR REPLACE FUNCTION get_user_feed_count(uid UUID)
RETURNS INTEGER AS $$
DECLARE
  total INTEGER;
BEGIN
  SELECT COUNT(*)::INTEGER INTO total
  FROM posts p
  JOIN threads t ON p.thread_id = t.id
  JOIN boards b ON t.board_id = b.id
  WHERE p.is_hidden = FALSE 
    AND p.parent_post_id IS NULL
    AND b.id IN (
      SELECT board_id FROM board_subscriptions WHERE user_id = uid
    );
  RETURN total;
END;
$$ LANGUAGE plpgsql;
