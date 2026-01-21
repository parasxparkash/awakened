-- Migration: Add Reddit-style nested comments support
-- This migration adds parent_post_id, reply_count, and depth columns to posts table

-- Add new columns to posts table
ALTER TABLE posts 
ADD COLUMN IF NOT EXISTS parent_post_id UUID REFERENCES posts(id) ON DELETE CASCADE,
ADD COLUMN IF NOT EXISTS reply_count INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS depth INTEGER DEFAULT 0;

-- Add new columns to pending_posts table
ALTER TABLE pending_posts 
ADD COLUMN IF NOT EXISTS parent_post_id UUID,
ADD COLUMN IF NOT EXISTS depth INTEGER DEFAULT 0;

-- Create indexes for efficient nested query performance
CREATE INDEX IF NOT EXISTS idx_posts_parent ON posts(parent_post_id);
CREATE INDEX IF NOT EXISTS idx_posts_depth ON posts(depth);

-- Update global_feed view to exclude replies (show only top-level posts)
CREATE OR REPLACE VIEW global_feed AS
SELECT 
  p.id,
  p.thread_id,
  p.parent_post_id,
  p.content,
  p.anon_hash,
  p.tripcode,
  p.upvote_count,
  p.reply_count,
  p.depth,
  p.created_at,
  t.title,
  b.slug as board
FROM posts p
JOIN threads t ON p.thread_id = t.id
JOIN boards b ON t.board_id = b.id
WHERE p.is_hidden = FALSE AND p.parent_post_id IS NULL
ORDER BY p.created_at DESC;

-- Function to increment reply count on parent post
CREATE OR REPLACE FUNCTION increment_reply_count(pid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE posts SET reply_count = reply_count + 1 WHERE id = pid;
END;
$$ LANGUAGE plpgsql;

-- Function to decrement reply count on parent post
CREATE OR REPLACE FUNCTION decrement_reply_count(pid UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE posts SET reply_count = GREATEST(reply_count - 1, 0) WHERE id = pid;
END;
$$ LANGUAGE plpgsql;

-- Function to get all posts in a thread (flat list for client-side tree building)
CREATE OR REPLACE FUNCTION get_thread_posts(tid UUID)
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
  is_reported BOOLEAN,
  created_at TIMESTAMPTZ
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id, p.thread_id, p.parent_post_id, p.content, 
    p.anon_hash, p.tripcode, p.user_id, p.upvote_count,
    p.reply_count, p.depth, p.is_reported, p.created_at
  FROM posts p
  WHERE p.thread_id = tid AND p.is_hidden = FALSE
  ORDER BY p.created_at ASC;
END;
$$ LANGUAGE plpgsql;

-- Function to get direct replies to a specific post
CREATE OR REPLACE FUNCTION get_post_replies(pid UUID)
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
  is_reported BOOLEAN,
  created_at TIMESTAMPTZ
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id, p.thread_id, p.parent_post_id, p.content, 
    p.anon_hash, p.tripcode, p.user_id, p.upvote_count,
    p.reply_count, p.depth, p.is_reported, p.created_at
  FROM posts p
  WHERE p.parent_post_id = pid AND p.is_hidden = FALSE
  ORDER BY p.created_at ASC;
END;
$$ LANGUAGE plpgsql;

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

-- Create triggers (drop first if exist)
DROP TRIGGER IF EXISTS trigger_increment_reply_count ON posts;
DROP TRIGGER IF EXISTS trigger_decrement_reply_count ON posts;

CREATE TRIGGER trigger_increment_reply_count
AFTER INSERT ON posts
FOR EACH ROW
EXECUTE FUNCTION update_parent_reply_count_on_insert();

CREATE TRIGGER trigger_decrement_reply_count
AFTER DELETE ON posts
FOR EACH ROW
EXECUTE FUNCTION update_parent_reply_count_on_delete();
