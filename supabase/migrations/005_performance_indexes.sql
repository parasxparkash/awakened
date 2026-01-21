-- Migration: Add performance indexes for common queries
-- These indexes optimize the feed, popular, and messaging queries

-- Posts: created_at is heavily used for sorting feeds
CREATE INDEX IF NOT EXISTS idx_posts_created_at ON posts(created_at DESC);

-- Posts: composite index for feed queries (hidden + parent + created)
CREATE INDEX IF NOT EXISTS idx_posts_feed ON posts(is_hidden, parent_post_id, created_at DESC) 
  WHERE is_hidden = FALSE AND parent_post_id IS NULL;

-- Posts: for user's own posts tab
CREATE INDEX IF NOT EXISTS idx_posts_user_created ON posts(user_id, created_at DESC);

-- Threads: for joining with posts
CREATE INDEX IF NOT EXISTS idx_threads_created ON threads(created_at DESC);

-- Conversations: for messaging queries by participant
CREATE INDEX IF NOT EXISTS idx_conversations_participant1 ON conversations(participant_1);
CREATE INDEX IF NOT EXISTS idx_conversations_participant2 ON conversations(participant_2);
CREATE INDEX IF NOT EXISTS idx_conversations_updated ON conversations(updated_at DESC);

-- Messages: for conversation message loading
CREATE INDEX IF NOT EXISTS idx_messages_conversation ON messages(conversation_id, created_at ASC);

-- Board subscriptions: composite for feed queries
CREATE INDEX IF NOT EXISTS idx_board_subs_user_board ON board_subscriptions(user_id, board_id);
