-- Data Retention Cleanup Migration
-- Messages: deleted after 1 week
-- Posts: deleted after 3 months (unless thread is pinned)

-- ============================================
-- CLEANUP FUNCTIONS
-- ============================================

-- Cleanup messages older than 1 week
CREATE OR REPLACE FUNCTION cleanup_old_messages()
RETURNS INTEGER AS $$
DECLARE
  deleted_count INTEGER;
BEGIN
  WITH deleted AS (
    DELETE FROM messages
    WHERE created_at < NOW() - INTERVAL '7 days'
    RETURNING id
  )
  SELECT COUNT(*) INTO deleted_count FROM deleted;
  
  -- Also cleanup empty conversations (no messages left)
  DELETE FROM conversations c
  WHERE NOT EXISTS (
    SELECT 1 FROM messages m WHERE m.conversation_id = c.id
  );
  
  RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- Cleanup posts older than 3 months (unless thread is pinned)
CREATE OR REPLACE FUNCTION cleanup_old_posts()
RETURNS INTEGER AS $$
DECLARE
  deleted_count INTEGER;
BEGIN
  WITH deleted AS (
    DELETE FROM posts p
    WHERE p.created_at < NOW() - INTERVAL '3 months'
      AND NOT EXISTS (
        SELECT 1 FROM threads t 
        WHERE t.id = p.thread_id 
          AND t.pinned = TRUE
      )
    RETURNING p.id
  )
  SELECT COUNT(*) INTO deleted_count FROM deleted;
  
  -- Cleanup threads with no posts remaining (unless pinned)
  DELETE FROM threads t
  WHERE NOT EXISTS (
    SELECT 1 FROM posts p WHERE p.thread_id = t.id
  )
  AND t.pinned = FALSE;
  
  RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- Combined cleanup function (can be called by scheduler)
CREATE OR REPLACE FUNCTION run_data_retention_cleanup()
RETURNS TABLE (messages_deleted INTEGER, posts_deleted INTEGER) AS $$
DECLARE
  msg_count INTEGER;
  post_count INTEGER;
BEGIN
  SELECT cleanup_old_messages() INTO msg_count;
  SELECT cleanup_old_posts() INTO post_count;
  
  RETURN QUERY SELECT msg_count, post_count;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- SCHEDULE CRON JOBS (requires pg_cron extension)
-- ============================================
-- Note: Run these manually after enabling pg_cron extension

-- To enable pg_cron:
-- 1. Go to Supabase Dashboard → Database → Extensions
-- 2. Search for "pg_cron" and enable it

-- Then run these to schedule the jobs:
/*
SELECT cron.schedule(
  'cleanup-old-messages',
  '0 3 * * *',
  $$SELECT cleanup_old_messages()$$
);

SELECT cron.schedule(
  'cleanup-old-posts',
  '0 4 * * *',
  $$SELECT cleanup_old_posts()$$
);
*/
