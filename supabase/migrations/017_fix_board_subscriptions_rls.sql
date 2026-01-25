-- Migration: Fix board_subscriptions RLS policies
-- Resolves 500 errors caused by conflicting RLS policies

-- ============================================
-- 1. Drop all existing policies to avoid conflicts
-- ============================================
DROP POLICY IF EXISTS "Users can manage own subscriptions" ON board_subscriptions;
DROP POLICY IF EXISTS board_subscriptions_read_policy ON board_subscriptions;
DROP POLICY IF EXISTS board_subscriptions_insert_policy ON board_subscriptions;
DROP POLICY IF EXISTS board_subscriptions_delete_policy ON board_subscriptions;
DROP POLICY IF EXISTS board_subscriptions_update_policy ON board_subscriptions;

-- ============================================
-- 2. Create proper RLS policies
-- ============================================

-- Read: Anyone can read board subscriptions (needed for public board member lists)
CREATE POLICY board_subscriptions_read_policy ON board_subscriptions
  FOR SELECT 
  USING (true);

-- Insert: Users can subscribe themselves, or moderators/creators can add members
CREATE POLICY board_subscriptions_insert_policy ON board_subscriptions
  FOR INSERT 
  WITH CHECK (
    -- User can subscribe themselves
    auth.uid() = user_id 
    OR
    -- Moderator can add members to their board
    EXISTS (
      SELECT 1 FROM board_subscriptions bs 
      WHERE bs.user_id = auth.uid() 
      AND bs.board_id = board_subscriptions.board_id 
      AND bs.role = 'moderator'
    )
    OR
    -- Board creator can add members
    EXISTS (
      SELECT 1 FROM boards b 
      WHERE b.id = board_subscriptions.board_id 
      AND b.creator_id = auth.uid()
    )
  );

-- Update: Only moderators/creators can update roles
CREATE POLICY board_subscriptions_update_policy ON board_subscriptions
  FOR UPDATE 
  USING (
    -- Moderator can update roles in their board
    EXISTS (
      SELECT 1 FROM board_subscriptions bs 
      WHERE bs.user_id = auth.uid() 
      AND bs.board_id = board_subscriptions.board_id 
      AND bs.role = 'moderator'
    )
    OR
    -- Board creator can update roles
    EXISTS (
      SELECT 1 FROM boards b 
      WHERE b.id = board_subscriptions.board_id 
      AND b.creator_id = auth.uid()
    )
  );

-- Delete: Users can unsubscribe themselves, or moderators/creators can remove members
CREATE POLICY board_subscriptions_delete_policy ON board_subscriptions
  FOR DELETE 
  USING (
    -- User can unsubscribe themselves
    auth.uid() = user_id 
    OR
    -- Moderator can remove members from their board
    EXISTS (
      SELECT 1 FROM board_subscriptions bs 
      WHERE bs.user_id = auth.uid() 
      AND bs.board_id = board_subscriptions.board_id 
      AND bs.role = 'moderator'
    )
    OR
    -- Board creator can remove members
    EXISTS (
      SELECT 1 FROM boards b 
      WHERE b.id = board_subscriptions.board_id 
      AND b.creator_id = auth.uid()
    )
  );
