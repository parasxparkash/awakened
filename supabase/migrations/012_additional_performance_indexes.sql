-- Migration: Additional performance indexes for optimized queries
-- These indexes optimize board thread queries, post aggregations, and search

-- Threads: Composite index for board thread listings (latest filter)
CREATE INDEX IF NOT EXISTS idx_threads_board_created ON threads(board_id, created_at DESC);

-- Threads: Composite index for board thread listings with pinned priority
CREATE INDEX IF NOT EXISTS idx_threads_board_pinned_created ON threads(board_id, pinned DESC NULLS LAST, created_at DESC);

-- Posts: Composite index for thread upvote aggregation (top filter)
CREATE INDEX IF NOT EXISTS idx_posts_thread_upvotes ON posts(thread_id, upvote_count DESC) WHERE is_hidden = FALSE;

-- Posts: Composite index for thread activity (popular filter)
CREATE INDEX IF NOT EXISTS idx_posts_thread_created ON posts(thread_id, created_at DESC) WHERE is_hidden = FALSE;

-- Posts: Index for user post queries with filters
CREATE INDEX IF NOT EXISTS idx_posts_user_parent_created ON posts(user_id, parent_post_id, created_at DESC) WHERE is_hidden = FALSE;

-- Boards: Index for slug lookups (already exists but ensure it's there)
CREATE INDEX IF NOT EXISTS idx_boards_slug ON boards(slug);

-- Threads: Index for board_id lookups (already exists but ensure it's there)
CREATE INDEX IF NOT EXISTS idx_threads_board_id ON threads(board_id);

-- Full-text search index for posts (for future search optimization)
-- Note: This requires the pg_trgm extension for better text search
-- CREATE EXTENSION IF NOT EXISTS pg_trgm;
-- CREATE INDEX IF NOT EXISTS idx_posts_content_trgm ON posts USING gin(content gin_trgm_ops);
