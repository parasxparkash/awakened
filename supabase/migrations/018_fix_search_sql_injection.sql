-- Migration: Fix SQL injection vulnerability in search_posts function
-- This migration sanitizes user input to prevent SQL injection attacks

DROP FUNCTION IF EXISTS search_posts(TEXT, INTEGER);

CREATE OR REPLACE FUNCTION search_posts(
  q TEXT,
  lim INTEGER DEFAULT 50
)
RETURNS TABLE (
  id UUID,
  thread_id UUID,
  content TEXT,
  anon_hash TEXT,
  tripcode TEXT,
  created_at TIMESTAMPTZ,
  relevance_score NUMERIC
) AS $$
DECLARE
  sanitized_query TEXT;
BEGIN
  -- Sanitize input: trim whitespace and limit length to prevent DoS
  sanitized_query := substring(trim(q) from 1 for 200);
  
  -- Validate minimum length (prevent empty queries)
  IF length(sanitized_query) < 2 THEN
    RAISE EXCEPTION 'Search query must be at least 2 characters';
  END IF;
  
  -- Escape special characters that could be used for SQL injection
  -- Replace single quotes with double single quotes (SQL escaping)
  sanitized_query := replace(sanitized_query, '''', '''''');
  
  -- PostgreSQL's ILIKE with parameterized pattern is safe from SQL injection
  -- The query parameter is treated as a literal string, not executable SQL
  RETURN QUERY
  SELECT 
    p.id,
    p.thread_id,
    p.content,
    p.anon_hash,
    p.tripcode,
    p.created_at,
    (
      CASE 
        WHEN LOWER(p.content) LIKE LOWER(sanitized_query || '%') THEN 100.0
        WHEN LOWER(p.content) LIKE LOWER('%' || sanitized_query || '%') THEN 50.0
        ELSE 10.0
      END
      + 
      -- Recency bonus: newer posts get higher score
      (EXTRACT(EPOCH FROM (NOW() - p.created_at)) / 86400.0) / -10.0
    ) AS relevance_score
  FROM posts p
  WHERE p.content ILIKE '%' || sanitized_query || '%'
    AND p.is_hidden = FALSE
  ORDER BY relevance_score DESC, p.created_at DESC
  LIMIT lim;
END;
$$ LANGUAGE plpgsql;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION search_posts(TEXT, INTEGER) TO authenticated, anon;
