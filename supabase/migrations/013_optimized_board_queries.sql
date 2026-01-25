-- Migration: Optimized board thread queries with RPC functions
-- These functions move aggregation logic to the database for better performance

-- ============================================
-- 1. get_board_threads_latest
-- ============================================
-- Get latest threads for a board with pagination
CREATE OR REPLACE FUNCTION get_board_threads_latest(
  p_board_id UUID,
  lim INTEGER DEFAULT 20,
  off INTEGER DEFAULT 0
)
RETURNS TABLE (
  id UUID,
  board_id UUID,
  title TEXT,
  pinned BOOLEAN,
  created_at TIMESTAMPTZ,
  user_id UUID,
  post_count BIGINT,
  total_upvotes BIGINT
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    t.id,
    t.board_id,
    t.title,
    t.pinned,
    t.created_at,
    t.user_id,
    COUNT(p.id)::BIGINT AS post_count,
    COALESCE(SUM(p.upvote_count), 0)::BIGINT AS total_upvotes
  FROM threads t
  LEFT JOIN posts p ON p.thread_id = t.id AND p.is_hidden = FALSE
  WHERE t.board_id = p_board_id
  GROUP BY t.id, t.board_id, t.title, t.pinned, t.created_at, t.user_id
  ORDER BY t.pinned DESC NULLS LAST, t.created_at DESC
  LIMIT lim
  OFFSET off;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 2. get_board_threads_top
-- ============================================
-- Get top threads by upvotes for a board
CREATE OR REPLACE FUNCTION get_board_threads_top(
  p_board_id UUID,
  lim INTEGER DEFAULT 20,
  off INTEGER DEFAULT 0
)
RETURNS TABLE (
  id UUID,
  board_id UUID,
  title TEXT,
  pinned BOOLEAN,
  created_at TIMESTAMPTZ,
  user_id UUID,
  post_count BIGINT,
  total_upvotes BIGINT
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    t.id,
    t.board_id,
    t.title,
    t.pinned,
    t.created_at,
    t.user_id,
    COUNT(p.id)::BIGINT AS post_count,
    COALESCE(SUM(p.upvote_count), 0)::BIGINT AS total_upvotes
  FROM threads t
  LEFT JOIN posts p ON p.thread_id = t.id AND p.is_hidden = FALSE
  WHERE t.board_id = p_board_id
  GROUP BY t.id, t.board_id, t.title, t.pinned, t.created_at, t.user_id
  ORDER BY t.pinned DESC NULLS LAST, total_upvotes DESC, t.created_at DESC
  LIMIT lim
  OFFSET off;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 3. get_board_threads_popular
-- ============================================
-- Get popular threads using weighted score (upvotes + recent activity)
CREATE OR REPLACE FUNCTION get_board_threads_popular(
  p_board_id UUID,
  lim INTEGER DEFAULT 20,
  off INTEGER DEFAULT 0,
  time_window_hours INTEGER DEFAULT 168 -- 7 days default
)
RETURNS TABLE (
  id UUID,
  board_id UUID,
  title TEXT,
  pinned BOOLEAN,
  created_at TIMESTAMPTZ,
  user_id UUID,
  post_count BIGINT,
  total_upvotes BIGINT,
  last_activity TIMESTAMPTZ,
  popularity_score NUMERIC
) AS $$
BEGIN
  RETURN QUERY
  WITH thread_stats AS (
    SELECT 
      t.id,
      t.board_id,
      t.title,
      t.pinned,
      t.created_at,
      t.user_id,
      COUNT(p.id)::BIGINT AS post_count,
      COALESCE(SUM(p.upvote_count), 0)::BIGINT AS total_upvotes,
      MAX(p.created_at) AS last_activity
    FROM threads t
    LEFT JOIN posts p ON p.thread_id = t.id AND p.is_hidden = FALSE
    WHERE t.board_id = p_board_id
      AND (p.created_at IS NULL OR p.created_at > NOW() - (time_window_hours || ' hours')::INTERVAL)
    GROUP BY t.id, t.board_id, t.title, t.pinned, t.created_at, t.user_id
  )
  SELECT 
    ts.id,
    ts.board_id,
    ts.title,
    ts.pinned,
    ts.created_at,
    ts.user_id,
    ts.post_count,
    ts.total_upvotes,
    COALESCE(ts.last_activity, ts.created_at) AS last_activity,
    -- Popularity score: upvotes / (hours_ago + 2)^1.5
    (ts.total_upvotes::NUMERIC / POWER(
      GREATEST(EXTRACT(EPOCH FROM (NOW() - COALESCE(ts.last_activity, ts.created_at))) / 3600.0, 0.1) + 2,
      1.5
    )) AS popularity_score
  FROM thread_stats ts
  ORDER BY ts.pinned DESC NULLS LAST, popularity_score DESC, ts.created_at DESC
  LIMIT lim
  OFFSET off;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 4. get_board_threads_count
-- ============================================
-- Get total count of threads for a board
CREATE OR REPLACE FUNCTION get_board_threads_count(p_board_id UUID)
RETURNS INTEGER AS $$
DECLARE
  total INTEGER;
BEGIN
  SELECT COUNT(*)::INTEGER INTO total
  FROM threads
  WHERE board_id = p_board_id;
  RETURN total;
END;
$$ LANGUAGE plpgsql;

-- Grants
GRANT EXECUTE ON FUNCTION get_board_threads_latest(UUID, INTEGER, INTEGER) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION get_board_threads_top(UUID, INTEGER, INTEGER) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION get_board_threads_popular(UUID, INTEGER, INTEGER, INTEGER) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION get_board_threads_count(UUID) TO authenticated, anon;
