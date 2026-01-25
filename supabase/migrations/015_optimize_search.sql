-- Migration: Optimize search function with better indexing and ranking
-- Improves search performance and relevance

-- Drop old search function
DROP FUNCTION IF EXISTS search_posts(TEXT);

-- Create optimized search function with ranking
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
BEGIN
  -- Use ILIKE for now (can be upgraded to full-text search later)
  -- Add relevance scoring based on:
  -- 1. Exact match at start of content (highest score)
  -- 2. Match anywhere in content (lower score)
  -- 3. Recency bonus (newer posts ranked higher)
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
        WHEN LOWER(p.content) LIKE LOWER(q || '%') THEN 100.0
        WHEN LOWER(p.content) LIKE LOWER('%' || q || '%') THEN 50.0
        ELSE 10.0
      END
      + 
      -- Recency bonus: newer posts get higher score
      (EXTRACT(EPOCH FROM (NOW() - p.created_at)) / 86400.0) / -10.0
    ) AS relevance_score
  FROM posts p
  WHERE p.content ILIKE '%' || q || '%'
    AND p.is_hidden = FALSE
  ORDER BY relevance_score DESC, p.created_at DESC
  LIMIT lim;
END;
$$ LANGUAGE plpgsql;

-- Grant
GRANT EXECUTE ON FUNCTION search_posts(TEXT, INTEGER) TO authenticated, anon;
