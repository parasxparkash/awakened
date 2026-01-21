-- Migration: User Blocking System
-- Allows users to block other users from messaging them

-- Create blocks table
CREATE TABLE IF NOT EXISTS blocks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  blocked_hash TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(blocker_id, blocked_hash)
);

-- Enable RLS
ALTER TABLE blocks ENABLE ROW LEVEL SECURITY;

-- RLS Policies for blocks
-- Users can view their own blocks
CREATE POLICY blocks_read_policy ON blocks
  FOR SELECT USING (auth.uid() = blocker_id);

-- Users can create their own blocks
CREATE POLICY blocks_insert_policy ON blocks
  FOR INSERT WITH CHECK (auth.uid() = blocker_id);

-- Users can delete their own blocks (unblock)
CREATE POLICY blocks_delete_policy ON blocks
  FOR DELETE USING (auth.uid() = blocker_id);

-- Create index for efficient lookups
CREATE INDEX IF NOT EXISTS idx_blocks_blocker ON blocks(blocker_id);
CREATE INDEX IF NOT EXISTS idx_blocks_blocked_hash ON blocks(blocked_hash);

-- Function to check if a user is blocked
CREATE OR REPLACE FUNCTION is_user_blocked(checker_id UUID, target_hash TEXT)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM blocks 
    WHERE blocker_id = checker_id 
    AND blocked_hash = target_hash
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION is_user_blocked(UUID, TEXT) TO authenticated;

-- Update messages RLS to prevent blocked users from sending messages
-- Drop existing insert policy if it exists
DROP POLICY IF EXISTS messages_insert_policy ON messages;

-- Create new insert policy that checks for blocks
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
    -- Check that neither participant has blocked the other
    AND NOT EXISTS (
      SELECT 1 FROM blocks b
      JOIN conversations c ON c.id = conversation_id
      JOIN users u ON u.id = b.blocker_id
      WHERE (
        (c.participant_1 = u.anon_hash AND c.participant_2 = sender_hash AND b.blocked_hash = sender_hash)
        OR (c.participant_2 = u.anon_hash AND c.participant_1 = sender_hash AND b.blocked_hash = sender_hash)
      )
    )
  );

-- Migration complete: User blocking system
