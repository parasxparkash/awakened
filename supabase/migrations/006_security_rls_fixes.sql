-- Migration: Critical RLS Security Fixes
-- This migration addresses all security vulnerabilities identified in the security audit
-- Run this in Supabase SQL Editor or via migrations

-- ============================================
-- 1. ENABLE RLS ON MISSING TABLES
-- ============================================

ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE pending_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE boards ENABLE ROW LEVEL SECURITY;
ALTER TABLE threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE tags ENABLE ROW LEVEL SECURITY;

-- ============================================
-- 2. FIX OVERLY PERMISSIVE POLICIES
-- ============================================

-- Fix: upvotes_delete_policy (was USING (true) - anyone could delete any upvote)
DROP POLICY IF EXISTS upvotes_delete_policy ON upvotes;
CREATE POLICY upvotes_delete_policy ON upvotes
  FOR DELETE USING (auth.uid() = user_id);

-- Fix: upvotes_insert_policy (ensure user owns the upvote)
DROP POLICY IF EXISTS upvotes_insert_policy ON upvotes;
CREATE POLICY upvotes_insert_policy ON upvotes
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Fix: notifications_read_policy (was USING (true) - anyone could read all notifications)
DROP POLICY IF EXISTS notifications_read_policy ON notifications;
CREATE POLICY notifications_read_policy ON notifications
  FOR SELECT USING (auth.uid() = user_id);

-- Fix: notifications_update_policy (was USING (true))
DROP POLICY IF EXISTS notifications_update_policy ON notifications;
CREATE POLICY notifications_update_policy ON notifications
  FOR UPDATE USING (auth.uid() = user_id);

-- Fix: board_subscriptions_insert_policy (ensure user owns subscription)
DROP POLICY IF EXISTS board_subscriptions_insert_policy ON board_subscriptions;
CREATE POLICY board_subscriptions_insert_policy ON board_subscriptions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Fix: board_subscriptions_delete_policy (was USING (true))
DROP POLICY IF EXISTS board_subscriptions_delete_policy ON board_subscriptions;
CREATE POLICY board_subscriptions_delete_policy ON board_subscriptions
  FOR DELETE USING (auth.uid() = user_id);

-- Fix: reports_read_policy (was USING (true) - anyone could read all reports)
DROP POLICY IF EXISTS reports_read_policy ON reports;
CREATE POLICY reports_read_policy ON reports
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
    OR reporter_id = auth.uid()
  );

-- Fix: bans_read_policy (was USING (true) - anyone could read all bans)
DROP POLICY IF EXISTS bans_read_policy ON bans;
CREATE POLICY bans_read_policy ON bans
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
    OR user_id = auth.uid()
  );

-- Fix: posts_insert_policy (require authentication and ownership)
DROP POLICY IF EXISTS posts_insert_policy ON posts;
CREATE POLICY posts_insert_policy ON posts
  FOR INSERT WITH CHECK (
    auth.uid() IS NOT NULL 
    AND auth.uid() = user_id
  );

-- Fix: posts_delete_policy (allow users to delete their own posts/replies)
DROP POLICY IF EXISTS posts_delete_policy ON posts;
CREATE POLICY posts_delete_policy ON posts
  FOR DELETE USING (
    auth.uid() = user_id OR
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

-- ============================================
-- 3. CONVERSATIONS POLICIES (CRITICAL - was completely unprotected)
-- ============================================

DROP POLICY IF EXISTS conversations_read_policy ON conversations;
CREATE POLICY conversations_read_policy ON conversations
  FOR SELECT USING (
    participant_1 = (SELECT anon_hash FROM users WHERE id = auth.uid())
    OR participant_2 = (SELECT anon_hash FROM users WHERE id = auth.uid())
  );

DROP POLICY IF EXISTS conversations_insert_policy ON conversations;
CREATE POLICY conversations_insert_policy ON conversations
  FOR INSERT WITH CHECK (
    participant_1 = (SELECT anon_hash FROM users WHERE id = auth.uid())
    OR participant_2 = (SELECT anon_hash FROM users WHERE id = auth.uid())
  );

DROP POLICY IF EXISTS conversations_update_policy ON conversations;
CREATE POLICY conversations_update_policy ON conversations
  FOR UPDATE USING (
    participant_1 = (SELECT anon_hash FROM users WHERE id = auth.uid())
    OR participant_2 = (SELECT anon_hash FROM users WHERE id = auth.uid())
  );

DROP POLICY IF EXISTS conversations_delete_policy ON conversations;
CREATE POLICY conversations_delete_policy ON conversations
  FOR DELETE USING (
    participant_1 = (SELECT anon_hash FROM users WHERE id = auth.uid())
    OR participant_2 = (SELECT anon_hash FROM users WHERE id = auth.uid())
  );

-- ============================================
-- 4. MESSAGES POLICIES (CRITICAL - was completely unprotected)
-- ============================================

DROP POLICY IF EXISTS messages_read_policy ON messages;
CREATE POLICY messages_read_policy ON messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM conversations c 
      WHERE c.id = conversation_id 
      AND (
        c.participant_1 = (SELECT anon_hash FROM users WHERE id = auth.uid())
        OR c.participant_2 = (SELECT anon_hash FROM users WHERE id = auth.uid())
      )
    )
  );

DROP POLICY IF EXISTS messages_insert_policy ON messages;
CREATE POLICY messages_insert_policy ON messages
  FOR INSERT WITH CHECK (
    sender_hash = (SELECT anon_hash FROM users WHERE id = auth.uid())
    AND EXISTS (
      SELECT 1 FROM conversations c 
      WHERE c.id = conversation_id 
      AND (
        c.participant_1 = (SELECT anon_hash FROM users WHERE id = auth.uid())
        OR c.participant_2 = (SELECT anon_hash FROM users WHERE id = auth.uid())
      )
    )
  );

DROP POLICY IF EXISTS messages_delete_policy ON messages;
CREATE POLICY messages_delete_policy ON messages
  FOR DELETE USING (
    sender_hash = (SELECT anon_hash FROM users WHERE id = auth.uid())
  );

-- ============================================
-- 5. PENDING POSTS POLICIES (was unprotected)
-- ============================================

DROP POLICY IF EXISTS pending_posts_read_policy ON pending_posts;
CREATE POLICY pending_posts_read_policy ON pending_posts
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
    OR user_id = auth.uid()
  );

DROP POLICY IF EXISTS pending_posts_insert_policy ON pending_posts;
CREATE POLICY pending_posts_insert_policy ON pending_posts
  FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS pending_posts_update_policy ON pending_posts;
CREATE POLICY pending_posts_update_policy ON pending_posts
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

DROP POLICY IF EXISTS pending_posts_delete_policy ON pending_posts;
CREATE POLICY pending_posts_delete_policy ON pending_posts
  FOR DELETE USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

-- ============================================
-- 6. BOARDS POLICIES (was unprotected)
-- ============================================

DROP POLICY IF EXISTS boards_read_policy ON boards;
CREATE POLICY boards_read_policy ON boards
  FOR SELECT USING (true);

DROP POLICY IF EXISTS boards_insert_policy ON boards;
CREATE POLICY boards_insert_policy ON boards
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

DROP POLICY IF EXISTS boards_update_policy ON boards;
CREATE POLICY boards_update_policy ON boards
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

DROP POLICY IF EXISTS boards_delete_policy ON boards;
CREATE POLICY boards_delete_policy ON boards
  FOR DELETE USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

-- ============================================
-- 7. THREADS POLICIES (was unprotected)
-- ============================================

DROP POLICY IF EXISTS threads_read_policy ON threads;
CREATE POLICY threads_read_policy ON threads
  FOR SELECT USING (true);

DROP POLICY IF EXISTS threads_insert_policy ON threads;
CREATE POLICY threads_insert_policy ON threads
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS threads_update_policy ON threads;
CREATE POLICY threads_update_policy ON threads
  FOR UPDATE USING (
    auth.uid() = user_id OR
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

DROP POLICY IF EXISTS threads_delete_policy ON threads;
CREATE POLICY threads_delete_policy ON threads
  FOR DELETE USING (
    auth.uid() = user_id OR
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

-- ============================================
-- 8. TAGS POLICIES (was unprotected)
-- ============================================

DROP POLICY IF EXISTS tags_read_policy ON tags;
CREATE POLICY tags_read_policy ON tags
  FOR SELECT USING (true);

DROP POLICY IF EXISTS tags_insert_policy ON tags;
CREATE POLICY tags_insert_policy ON tags
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS tags_update_policy ON tags;
CREATE POLICY tags_update_policy ON tags
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

DROP POLICY IF EXISTS tags_delete_policy ON tags;
CREATE POLICY tags_delete_policy ON tags
  FOR DELETE USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_moderator = TRUE)
  );

-- ============================================
-- 9. SERVER-SIDE RATE LIMITING FUNCTION
-- ============================================

-- Function to check if user can post (server-side rate limiting)
CREATE OR REPLACE FUNCTION can_user_post(uid UUID, daily_limit INTEGER DEFAULT 5)
RETURNS BOOLEAN AS $$
DECLARE
  today_count INTEGER;
  user_banned BOOLEAN;
BEGIN
  -- Check if user is banned
  SELECT is_banned INTO user_banned FROM users WHERE id = uid;
  IF user_banned THEN
    RETURN FALSE;
  END IF;
  
  -- Count posts from today
  SELECT COUNT(*) INTO today_count
  FROM posts
  WHERE user_id = uid
    AND created_at >= CURRENT_DATE;
  
  RETURN today_count < daily_limit;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to create post with server-side rate limiting
CREATE OR REPLACE FUNCTION create_post_with_limit(
  p_thread_id UUID,
  p_content TEXT,
  p_parent_post_id UUID DEFAULT NULL,
  p_tripcode TEXT DEFAULT NULL,
  p_daily_limit INTEGER DEFAULT 5
)
RETURNS posts AS $$
DECLARE
  v_user_id UUID;
  v_anon_hash TEXT;
  v_depth INTEGER;
  v_new_post posts;
BEGIN
  -- Get current user
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  
  -- Check rate limit
  IF NOT can_user_post(v_user_id, p_daily_limit) THEN
    RAISE EXCEPTION 'Daily post limit exceeded or user is banned';
  END IF;
  
  -- Validate content
  IF p_content IS NULL OR LENGTH(TRIM(p_content)) = 0 THEN
    RAISE EXCEPTION 'Content cannot be empty';
  END IF;
  
  IF LENGTH(p_content) > 10000 THEN
    RAISE EXCEPTION 'Content exceeds maximum length of 10000 characters';
  END IF;
  
  -- Get user's anon_hash
  SELECT anon_hash INTO v_anon_hash FROM users WHERE id = v_user_id;
  
  -- Calculate depth
  IF p_parent_post_id IS NOT NULL THEN
    SELECT depth + 1 INTO v_depth FROM posts WHERE id = p_parent_post_id;
    IF v_depth IS NULL THEN
      v_depth := 1;
    END IF;
  ELSE
    v_depth := 0;
  END IF;
  
  -- Insert the post
  INSERT INTO posts (thread_id, content, anon_hash, tripcode, user_id, parent_post_id, depth)
  VALUES (p_thread_id, p_content, v_anon_hash, p_tripcode, v_user_id, p_parent_post_id, v_depth)
  RETURNING * INTO v_new_post;
  
  -- Update user's post count
  UPDATE users SET post_count = post_count + 1 WHERE id = v_user_id;
  
  RETURN v_new_post;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION can_user_post(UUID, INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION create_post_with_limit(UUID, TEXT, UUID, TEXT, INTEGER) TO authenticated;

-- ============================================
-- 10. ADDITIONAL SECURITY CONSTRAINTS
-- ============================================

-- Add check constraint for content length on posts
ALTER TABLE posts DROP CONSTRAINT IF EXISTS posts_content_length_check;
ALTER TABLE posts ADD CONSTRAINT posts_content_length_check 
  CHECK (LENGTH(content) <= 10000);

-- Add check constraint for content length on pending_posts
ALTER TABLE pending_posts DROP CONSTRAINT IF EXISTS pending_posts_content_length_check;
ALTER TABLE pending_posts ADD CONSTRAINT pending_posts_content_length_check 
  CHECK (LENGTH(content) <= 10000);

-- Add check constraint for message content length
ALTER TABLE messages DROP CONSTRAINT IF EXISTS messages_content_length_check;
ALTER TABLE messages ADD CONSTRAINT messages_content_length_check 
  CHECK (LENGTH(content) <= 5000);

-- Add check constraint for report reason length
ALTER TABLE reports DROP CONSTRAINT IF EXISTS reports_reason_length_check;
ALTER TABLE reports ADD CONSTRAINT reports_reason_length_check 
  CHECK (LENGTH(reason) <= 1000);

-- Add check constraint for ban reason length
ALTER TABLE bans DROP CONSTRAINT IF EXISTS bans_reason_length_check;
ALTER TABLE bans ADD CONSTRAINT bans_reason_length_check 
  CHECK (LENGTH(reason) <= 1000);

-- Migration complete: Security audit fixes - RLS policies, rate limiting, content constraints
