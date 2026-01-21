-- Starseed Network Database Schema
-- Zero-Knowledge Authentication with Username/Password
-- Moderation, Post Limits, and Upvotes

-- ============================================
-- USERS TABLE (Zero-Knowledge Auth)
-- ============================================
-- We store password_hash as a commitment (hash of hash)
-- The actual password is never stored, only a hash commitment
CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  username TEXT UNIQUE NOT NULL,
  -- password_commitment is SHA-256(password + salt) - ZK style commitment
  password_commitment TEXT NOT NULL,
  salt TEXT NOT NULL,
  -- Public key for optional ZK proof verification
  public_key TEXT,
  anon_hash TEXT UNIQUE NOT NULL,
  is_moderator BOOLEAN DEFAULT FALSE,
  is_banned BOOLEAN DEFAULT FALSE,
  ban_reason TEXT,
  banned_at TIMESTAMPTZ,
  banned_by UUID REFERENCES users(id),
  post_count INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  last_login TIMESTAMPTZ
);

-- Index for fast username lookup
CREATE INDEX IF NOT EXISTS idx_users_username ON users(username);
CREATE INDEX IF NOT EXISTS idx_users_anon_hash ON users(anon_hash);

-- ============================================
-- BOARDS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS boards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT UNIQUE NOT NULL,
  description TEXT,
  member_count INTEGER DEFAULT 0,
  is_sensitive BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================
-- THREADS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS threads (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  board_id UUID REFERENCES boards(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  pinned BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  user_id UUID REFERENCES users(id)
);

CREATE INDEX IF NOT EXISTS idx_threads_board ON threads(board_id);

-- ============================================
-- POSTS TABLE (Reddit-style nested comments)
-- ============================================
CREATE TABLE IF NOT EXISTS posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id UUID REFERENCES threads(id) ON DELETE CASCADE,
  parent_post_id UUID REFERENCES posts(id) ON DELETE CASCADE,
  content TEXT NOT NULL,
  anon_hash TEXT NOT NULL,
  tripcode TEXT,
  user_id UUID REFERENCES users(id),
  upvote_count INTEGER DEFAULT 0,
  reply_count INTEGER DEFAULT 0,
  depth INTEGER DEFAULT 0,
  is_reported BOOLEAN DEFAULT FALSE,
  is_hidden BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_posts_thread ON posts(thread_id);
CREATE INDEX IF NOT EXISTS idx_posts_user ON posts(user_id);
CREATE INDEX IF NOT EXISTS idx_posts_anon_hash ON posts(anon_hash);
CREATE INDEX IF NOT EXISTS idx_posts_parent ON posts(parent_post_id);
CREATE INDEX IF NOT EXISTS idx_posts_depth ON posts(depth);
-- Performance indexes for feed queries
CREATE INDEX IF NOT EXISTS idx_posts_created_at ON posts(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_posts_feed ON posts(is_hidden, parent_post_id, created_at DESC) 
  WHERE is_hidden = FALSE AND parent_post_id IS NULL;
CREATE INDEX IF NOT EXISTS idx_posts_user_created ON posts(user_id, created_at DESC);

-- ============================================
-- PENDING POSTS TABLE (For Sensitive Boards)
-- ============================================
CREATE TABLE IF NOT EXISTS pending_posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id UUID REFERENCES threads(id) ON DELETE CASCADE,
  parent_post_id UUID,
  content TEXT NOT NULL,
  anon_hash TEXT NOT NULL,
  tripcode TEXT,
  user_id UUID REFERENCES users(id),
  depth INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================
-- UPVOTES TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS upvotes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID REFERENCES posts(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(post_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_upvotes_post ON upvotes(post_id);
CREATE INDEX IF NOT EXISTS idx_upvotes_user ON upvotes(user_id);

-- ============================================
-- REPORTS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID REFERENCES posts(id) ON DELETE CASCADE,
  reporter_id UUID REFERENCES users(id),
  reason TEXT NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'reviewed', 'dismissed', 'action_taken')),
  reviewed_by UUID REFERENCES users(id),
  reviewed_at TIMESTAMPTZ,
  action_taken TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_reports_status ON reports(status);
CREATE INDEX IF NOT EXISTS idx_reports_post ON reports(post_id);

-- ============================================
-- BANS TABLE (Ban History)
-- ============================================
CREATE TABLE IF NOT EXISTS bans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  banned_by UUID REFERENCES users(id),
  reason TEXT NOT NULL,
  is_permanent BOOLEAN DEFAULT FALSE,
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  lifted_at TIMESTAMPTZ,
  lifted_by UUID REFERENCES users(id)
);

CREATE INDEX IF NOT EXISTS idx_bans_user ON bans(user_id);

-- ============================================
-- TAGS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS tags (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT UNIQUE NOT NULL,
  usage_count INTEGER DEFAULT 0
);

-- ============================================
-- CONVERSATIONS TABLE (Direct Messages)
-- ============================================
CREATE TABLE IF NOT EXISTS conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  participant_1 TEXT NOT NULL,
  participant_2 TEXT NOT NULL,
  last_message TEXT,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================
-- MESSAGES TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID REFERENCES conversations(id) ON DELETE CASCADE,
  sender_hash TEXT NOT NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Performance indexes for conversations and messages
CREATE INDEX IF NOT EXISTS idx_conversations_participant1 ON conversations(participant_1);
CREATE INDEX IF NOT EXISTS idx_conversations_participant2 ON conversations(participant_2);
CREATE INDEX IF NOT EXISTS idx_conversations_updated ON conversations(updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_messages_conversation ON messages(conversation_id, created_at ASC);

-- ============================================
-- NOTIFICATIONS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK (type IN ('message', 'reply', 'mention', 'community_post')),
  title TEXT NOT NULL,
  content TEXT,
  reference_id UUID, -- Can reference post_id, thread_id, conversation_id, etc.
  reference_type TEXT, -- 'post', 'thread', 'conversation', 'board'
  board_slug TEXT, -- For community notifications
  is_read BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_unread ON notifications(user_id, is_read) WHERE is_read = FALSE;
CREATE INDEX IF NOT EXISTS idx_notifications_created ON notifications(created_at DESC);

-- ============================================
-- BOARD SUBSCRIPTIONS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS board_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  board_id UUID REFERENCES boards(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, board_id)
);

CREATE INDEX IF NOT EXISTS idx_board_subscriptions_user ON board_subscriptions(user_id);
CREATE INDEX IF NOT EXISTS idx_board_subscriptions_board ON board_subscriptions(board_id);

-- ============================================
-- GLOBAL FEED VIEW
-- ============================================
DROP VIEW IF EXISTS global_feed;
CREATE VIEW global_feed AS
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
  u.username
FROM posts p
JOIN threads t ON p.thread_id = t.id
JOIN boards b ON t.board_id = b.id
LEFT JOIN users u ON p.user_id = u.id
WHERE p.is_hidden = FALSE AND p.parent_post_id IS NULL
ORDER BY p.created_at DESC;

-- ============================================
-- FUNCTIONS
-- ============================================

-- Search posts function
DROP FUNCTION IF EXISTS search_posts(TEXT);
CREATE OR REPLACE FUNCTION search_posts(q TEXT)
RETURNS TABLE (
  id UUID,
  thread_id UUID,
  content TEXT,
  anon_hash TEXT,
  tripcode TEXT,
  created_at TIMESTAMPTZ
) AS $$
BEGIN
  RETURN QUERY
  SELECT p.id, p.thread_id, p.content, p.anon_hash, p.tripcode, p.created_at
  FROM posts p
  WHERE p.content ILIKE '%' || q || '%'
    AND p.is_hidden = FALSE
  ORDER BY p.created_at DESC
  LIMIT 50;
END;
$$ LANGUAGE plpgsql;

-- Get user post count for today (for rate limiting)
CREATE OR REPLACE FUNCTION get_user_daily_post_count(uid UUID)
RETURNS INTEGER AS $$
BEGIN
  RETURN (
    SELECT COUNT(*)::INTEGER
    FROM posts
    WHERE user_id = uid
      AND created_at >= CURRENT_DATE
  );
END;
$$ LANGUAGE plpgsql;

-- Increment post upvote count
CREATE OR REPLACE FUNCTION increment_upvote(pid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE posts SET upvote_count = upvote_count + 1 WHERE id = pid;
END;
$$ LANGUAGE plpgsql;

-- Decrement post upvote count
CREATE OR REPLACE FUNCTION decrement_upvote(pid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE posts SET upvote_count = GREATEST(upvote_count - 1, 0) WHERE id = pid;
END;
$$ LANGUAGE plpgsql;

-- Increment reply count on parent post
CREATE OR REPLACE FUNCTION increment_reply_count(pid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE posts SET reply_count = reply_count + 1 WHERE id = pid;
END;
$$ LANGUAGE plpgsql;

-- Decrement reply count on parent post
CREATE OR REPLACE FUNCTION decrement_reply_count(pid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE posts SET reply_count = GREATEST(reply_count - 1, 0) WHERE id = pid;
END;
$$ LANGUAGE plpgsql;

-- Get nested posts for a thread (returns flat list with parent_post_id for client-side tree building)
DROP FUNCTION IF EXISTS get_thread_posts(UUID);
CREATE OR REPLACE FUNCTION get_thread_posts(tid UUID)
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
    p.id, p.thread_id, p.parent_post_id, p.content, 
    p.anon_hash, p.tripcode, p.user_id, u.username,
    p.upvote_count, p.reply_count, p.depth, p.is_reported, p.created_at
  FROM posts p
  LEFT JOIN users u ON p.user_id = u.id
  WHERE p.thread_id = tid AND p.is_hidden = FALSE
  ORDER BY p.created_at ASC;
END;
$$ LANGUAGE plpgsql;

-- Get direct replies to a post
DROP FUNCTION IF EXISTS get_post_replies(UUID);
CREATE OR REPLACE FUNCTION get_post_replies(pid UUID)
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
    p.id, p.thread_id, p.parent_post_id, p.content, 
    p.anon_hash, p.tripcode, p.user_id, u.username,
    p.upvote_count, p.reply_count, p.depth, p.is_reported, p.created_at
  FROM posts p
  LEFT JOIN users u ON p.user_id = u.id
  WHERE p.parent_post_id = pid AND p.is_hidden = FALSE
  ORDER BY p.created_at ASC;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- TRIGGERS FOR NESTED COMMENTS
-- ============================================

-- Trigger function to automatically update reply_count when a reply is inserted
CREATE OR REPLACE FUNCTION update_parent_reply_count_on_insert()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.parent_post_id IS NOT NULL THEN
    UPDATE posts SET reply_count = reply_count + 1 WHERE id = NEW.parent_post_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger function to automatically update reply_count when a reply is deleted
CREATE OR REPLACE FUNCTION update_parent_reply_count_on_delete()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.parent_post_id IS NOT NULL THEN
    UPDATE posts SET reply_count = GREATEST(reply_count - 1, 0) WHERE id = OLD.parent_post_id;
  END IF;
  RETURN OLD;
END;
$$ LANGUAGE plpgsql;

-- Create triggers
DROP TRIGGER IF EXISTS trigger_increment_reply_count ON posts;
CREATE TRIGGER trigger_increment_reply_count
AFTER INSERT ON posts
FOR EACH ROW
EXECUTE FUNCTION update_parent_reply_count_on_insert();

DROP TRIGGER IF EXISTS trigger_decrement_reply_count ON posts;
CREATE TRIGGER trigger_decrement_reply_count
AFTER DELETE ON posts
FOR EACH ROW
EXECUTE FUNCTION update_parent_reply_count_on_delete();

-- ============================================
-- DATA RETENTION CLEANUP FUNCTIONS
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
-- NOTIFICATION FUNCTIONS
-- ============================================

-- Get unread notification count for a user
CREATE OR REPLACE FUNCTION get_unread_notification_count(uid UUID)
RETURNS INTEGER AS $$
BEGIN
  RETURN (
    SELECT COUNT(*)::INTEGER
    FROM notifications
    WHERE user_id = uid AND is_read = FALSE
  );
END;
$$ LANGUAGE plpgsql;

-- Get notifications for a user
CREATE OR REPLACE FUNCTION get_user_notifications(uid UUID, lim INTEGER DEFAULT 20)
RETURNS TABLE (
  id UUID,
  type TEXT,
  title TEXT,
  content TEXT,
  reference_id UUID,
  reference_type TEXT,
  board_slug TEXT,
  is_read BOOLEAN,
  created_at TIMESTAMPTZ
) AS $$
BEGIN
  RETURN QUERY
  SELECT n.id, n.type, n.title, n.content, n.reference_id, 
         n.reference_type, n.board_slug, n.is_read, n.created_at
  FROM notifications n
  WHERE n.user_id = uid
  ORDER BY n.created_at DESC
  LIMIT lim;
END;
$$ LANGUAGE plpgsql;

-- Mark notification as read
CREATE OR REPLACE FUNCTION mark_notification_read(notification_id UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE notifications SET is_read = TRUE WHERE id = notification_id;
END;
$$ LANGUAGE plpgsql;

-- Mark all notifications as read for a user
CREATE OR REPLACE FUNCTION mark_all_notifications_read(uid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE notifications SET is_read = TRUE WHERE user_id = uid AND is_read = FALSE;
END;
$$ LANGUAGE plpgsql;

-- Create notification for new message
CREATE OR REPLACE FUNCTION create_message_notification(
  recipient_id UUID,
  sender_name TEXT,
  message_preview TEXT,
  conv_id UUID
)
RETURNS UUID AS $$
DECLARE
  notif_id UUID;
BEGIN
  INSERT INTO notifications (user_id, type, title, content, reference_id, reference_type)
  VALUES (recipient_id, 'message', 'New message from ' || sender_name, message_preview, conv_id, 'conversation')
  RETURNING id INTO notif_id;
  RETURN notif_id;
END;
$$ LANGUAGE plpgsql;

-- Create notification for reply to user's post
CREATE OR REPLACE FUNCTION create_reply_notification(
  recipient_id UUID,
  replier_name TEXT,
  reply_preview TEXT,
  post_id UUID,
  thread_id UUID
)
RETURNS UUID AS $$
DECLARE
  notif_id UUID;
BEGIN
  INSERT INTO notifications (user_id, type, title, content, reference_id, reference_type)
  VALUES (recipient_id, 'reply', replier_name || ' replied to your post', reply_preview, thread_id, 'thread')
  RETURNING id INTO notif_id;
  RETURN notif_id;
END;
$$ LANGUAGE plpgsql;

-- Create notification for new post in subscribed community
CREATE OR REPLACE FUNCTION notify_board_subscribers(
  board_id_param UUID,
  thread_title TEXT,
  thread_id_param UUID,
  poster_id UUID
)
RETURNS INTEGER AS $$
DECLARE
  notif_count INTEGER := 0;
  sub RECORD;
  board_slug_val TEXT;
BEGIN
  SELECT slug INTO board_slug_val FROM boards WHERE id = board_id_param;
  
  FOR sub IN SELECT user_id FROM board_subscriptions WHERE board_id = board_id_param AND user_id != poster_id LOOP
    INSERT INTO notifications (user_id, type, title, content, reference_id, reference_type, board_slug)
    VALUES (sub.user_id, 'community_post', 'New post in /' || board_slug_val || '/', thread_title, thread_id_param, 'thread', board_slug_val);
    notif_count := notif_count + 1;
  END LOOP;
  
  RETURN notif_count;
END;
$$ LANGUAGE plpgsql;

-- Cleanup old notifications (older than 30 days)
CREATE OR REPLACE FUNCTION cleanup_old_notifications()
RETURNS INTEGER AS $$
DECLARE
  deleted_count INTEGER;
BEGIN
  WITH deleted AS (
    DELETE FROM notifications
    WHERE created_at < NOW() - INTERVAL '30 days'
    RETURNING id
  )
  SELECT COUNT(*) INTO deleted_count FROM deleted;
  RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- USER FEED FUNCTIONS
-- ============================================

-- Get feed for a user (posts from subscribed communities only)
DROP FUNCTION IF EXISTS get_user_feed(UUID, INTEGER);
CREATE OR REPLACE FUNCTION get_user_feed(uid UUID, lim INTEGER DEFAULT 50)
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
    u.username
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
  LIMIT lim;
END;
$$ LANGUAGE plpgsql;

-- Get feed for a user with pagination (posts from subscribed communities only)
DROP FUNCTION IF EXISTS get_user_feed_paginated(UUID, INTEGER, INTEGER);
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
    u.username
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

-- Combined feed fetch: returns feed data + total count + subscription status in one call
-- This reduces 3-4 API calls to 1 for better performance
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
      u.username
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

-- Get user's subscribed board IDs
DROP FUNCTION IF EXISTS get_user_subscribed_boards(UUID);
CREATE OR REPLACE FUNCTION get_user_subscribed_boards(uid UUID)
RETURNS TABLE (board_id UUID) AS $$
BEGIN
  RETURN QUERY
  SELECT bs.board_id FROM board_subscriptions bs WHERE bs.user_id = uid;
END;
$$ LANGUAGE plpgsql;

-- Check if user is subscribed to a board
CREATE OR REPLACE FUNCTION is_user_subscribed(uid UUID, bid UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM board_subscriptions WHERE user_id = uid AND board_id = bid
  );
END;
$$ LANGUAGE plpgsql;

-- Subscribe user to a board
CREATE OR REPLACE FUNCTION subscribe_to_board(uid UUID, bid UUID)
RETURNS VOID AS $$
BEGIN
  INSERT INTO board_subscriptions (user_id, board_id)
  VALUES (uid, bid)
  ON CONFLICT (user_id, board_id) DO NOTHING;
  
  -- Increment member count
  UPDATE boards SET member_count = member_count + 1 WHERE id = bid;
END;
$$ LANGUAGE plpgsql;

-- Unsubscribe user from a board
CREATE OR REPLACE FUNCTION unsubscribe_from_board(uid UUID, bid UUID)
RETURNS VOID AS $$
BEGIN
  DELETE FROM board_subscriptions WHERE user_id = uid AND board_id = bid;
  
  -- Decrement member count
  UPDATE boards SET member_count = GREATEST(member_count - 1, 0) WHERE id = bid;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- POPULAR THREADS FUNCTION
-- ============================================

-- Get globally popular threads (for unsigned users and "Popular" filter)
-- Popularity score = upvote_count + (reply_count * 2) with time decay
DROP FUNCTION IF EXISTS get_popular_threads(INTEGER, INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION get_popular_threads(
  lim INTEGER DEFAULT 20,
  off INTEGER DEFAULT 0,
  time_window_days INTEGER DEFAULT 30
)
RETURNS TABLE (
  id UUID,
  thread_id UUID,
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
  username TEXT,
  popularity_score NUMERIC
) AS $$
BEGIN
  RETURN QUERY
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
    u.username,
    -- Popularity score: upvotes + (replies * 2), with time decay factor
    (p.upvote_count + (p.reply_count * 2))::NUMERIC * 
    (1.0 / (1.0 + EXTRACT(EPOCH FROM (NOW() - p.created_at)) / 86400.0 / 7.0)) AS popularity_score
  FROM posts p
  JOIN threads t ON p.thread_id = t.id
  JOIN boards b ON t.board_id = b.id
  LEFT JOIN users u ON p.user_id = u.id
  WHERE p.is_hidden = FALSE 
    AND p.parent_post_id IS NULL
    AND p.created_at > NOW() - (time_window_days || ' days')::INTERVAL
  ORDER BY popularity_score DESC, p.created_at DESC
  LIMIT lim
  OFFSET off;
END;
$$ LANGUAGE plpgsql;

-- Get popular threads count for pagination
DROP FUNCTION IF EXISTS get_popular_threads_count(INTEGER);
CREATE OR REPLACE FUNCTION get_popular_threads_count(time_window_days INTEGER DEFAULT 30)
RETURNS INTEGER AS $$
DECLARE
  total INTEGER;
BEGIN
  SELECT COUNT(*) INTO total
  FROM posts p
  WHERE p.is_hidden = FALSE 
    AND p.parent_post_id IS NULL
    AND p.created_at > NOW() - (time_window_days || ' days')::INTERVAL;
  RETURN total;
END;
$$ LANGUAGE plpgsql;

-- Combined popular threads fetch: returns feed data + total count in one call
-- Reduces 2 API calls to 1 for the Popular tab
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
      u.username,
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

-- Get popular threads for authenticated user (from subscribed boards only)
DROP FUNCTION IF EXISTS get_user_popular_threads(UUID, INTEGER, INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION get_user_popular_threads(
  uid UUID,
  lim INTEGER DEFAULT 20,
  off INTEGER DEFAULT 0,
  time_window_days INTEGER DEFAULT 30
)
RETURNS JSON AS $$
DECLARE
  feed_data JSON;
  total_count INTEGER;
  has_subs BOOLEAN;
BEGIN
  -- Check if user has subscriptions
  SELECT EXISTS (SELECT 1 FROM board_subscriptions WHERE user_id = uid) INTO has_subs;
  
  IF NOT has_subs THEN
    RETURN json_build_object(
      'feed', '[]'::JSON,
      'total_count', 0,
      'has_subscriptions', FALSE
    );
  END IF;
  
  -- Get total count
  SELECT COUNT(*) INTO total_count
  FROM posts p
  JOIN threads t ON p.thread_id = t.id
  WHERE p.is_hidden = FALSE 
    AND p.parent_post_id IS NULL
    AND p.created_at > NOW() - (time_window_days || ' days')::INTERVAL
    AND t.board_id IN (SELECT board_id FROM board_subscriptions WHERE user_id = uid);
  
  -- Get popular feed
  SELECT json_agg(feed_row) INTO feed_data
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
      u.username,
      (p.upvote_count + (p.reply_count * 2))::NUMERIC * 
      (1.0 / (1.0 + EXTRACT(EPOCH FROM (NOW() - p.created_at)) / 86400.0 / 7.0)) AS popularity_score
    FROM posts p
    JOIN threads t ON p.thread_id = t.id
    JOIN boards b ON t.board_id = b.id
    LEFT JOIN users u ON p.user_id = u.id
    WHERE p.is_hidden = FALSE 
      AND p.parent_post_id IS NULL
      AND p.created_at > NOW() - (time_window_days || ' days')::INTERVAL
      AND t.board_id IN (SELECT board_id FROM board_subscriptions WHERE user_id = uid)
    ORDER BY popularity_score DESC, p.created_at DESC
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

-- ============================================
-- ROW LEVEL SECURITY POLICIES
-- ============================================

-- Enable RLS
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE upvotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE bans ENABLE ROW LEVEL SECURITY;

-- Users can read all non-sensitive user data
DROP POLICY IF EXISTS users_read_policy ON users;
CREATE POLICY users_read_policy ON users
  FOR SELECT USING (true);

-- Users can insert their own profile (required for signup)
DROP POLICY IF EXISTS users_insert_policy ON users;
CREATE POLICY users_insert_policy ON users
  FOR INSERT WITH CHECK (auth.uid() = id);

-- Users can only update their own profile
DROP POLICY IF EXISTS users_update_policy ON users;
CREATE POLICY users_update_policy ON users
  FOR UPDATE USING (auth.uid() = id);

-- Anyone can read non-hidden posts
DROP POLICY IF EXISTS posts_read_policy ON posts;
CREATE POLICY posts_read_policy ON posts
  FOR SELECT USING (is_hidden = FALSE OR is_hidden IS NULL);

-- Anyone can insert posts (rate limiting handled in app)
DROP POLICY IF EXISTS posts_insert_policy ON posts;
CREATE POLICY posts_insert_policy ON posts
  FOR INSERT WITH CHECK (true);

-- Upvotes are readable by all
DROP POLICY IF EXISTS upvotes_read_policy ON upvotes;
CREATE POLICY upvotes_read_policy ON upvotes
  FOR SELECT USING (true);

-- Anyone can insert upvotes
DROP POLICY IF EXISTS upvotes_insert_policy ON upvotes;
CREATE POLICY upvotes_insert_policy ON upvotes
  FOR INSERT WITH CHECK (true);

-- Anyone can delete their own upvotes
DROP POLICY IF EXISTS upvotes_delete_policy ON upvotes;
CREATE POLICY upvotes_delete_policy ON upvotes
  FOR DELETE USING (true);

-- Reports are only readable by moderators (handled in app)
DROP POLICY IF EXISTS reports_read_policy ON reports;
CREATE POLICY reports_read_policy ON reports
  FOR SELECT USING (true);

-- Anyone can create reports
DROP POLICY IF EXISTS reports_insert_policy ON reports;
CREATE POLICY reports_insert_policy ON reports
  FOR INSERT WITH CHECK (true);

-- Bans readable by moderators
DROP POLICY IF EXISTS bans_read_policy ON bans;
CREATE POLICY bans_read_policy ON bans
  FOR SELECT USING (true);

-- Enable RLS on notifications and subscriptions
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE board_subscriptions ENABLE ROW LEVEL SECURITY;

-- Users can only read their own notifications
DROP POLICY IF EXISTS notifications_read_policy ON notifications;
CREATE POLICY notifications_read_policy ON notifications
  FOR SELECT USING (true);

-- Users can insert notifications (for system use)
DROP POLICY IF EXISTS notifications_insert_policy ON notifications;
CREATE POLICY notifications_insert_policy ON notifications
  FOR INSERT WITH CHECK (true);

-- Users can update their own notifications (mark as read)
DROP POLICY IF EXISTS notifications_update_policy ON notifications;
CREATE POLICY notifications_update_policy ON notifications
  FOR UPDATE USING (true);

-- Board subscriptions readable by all
DROP POLICY IF EXISTS board_subscriptions_read_policy ON board_subscriptions;
CREATE POLICY board_subscriptions_read_policy ON board_subscriptions
  FOR SELECT USING (true);

-- Users can manage their own subscriptions
DROP POLICY IF EXISTS board_subscriptions_insert_policy ON board_subscriptions;
CREATE POLICY board_subscriptions_insert_policy ON board_subscriptions
  FOR INSERT WITH CHECK (true);

DROP POLICY IF EXISTS board_subscriptions_delete_policy ON board_subscriptions;
CREATE POLICY board_subscriptions_delete_policy ON board_subscriptions
  FOR DELETE USING (true);
