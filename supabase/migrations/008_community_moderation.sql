-- Migration: Community Moderation System
-- Adds creator_id to boards and role to board_subscriptions
-- Enforces: one community creation per user, one moderation per user

-- ============================================
-- 1. Add creator_id to boards table
-- ============================================
ALTER TABLE boards ADD COLUMN IF NOT EXISTS creator_id UUID REFERENCES users(id) ON DELETE SET NULL;

-- Create unique index to enforce one community per user
CREATE UNIQUE INDEX IF NOT EXISTS idx_boards_creator_unique ON boards(creator_id) WHERE creator_id IS NOT NULL;

-- ============================================
-- 2. Add role column to board_subscriptions
-- ============================================
ALTER TABLE board_subscriptions ADD COLUMN IF NOT EXISTS role TEXT DEFAULT 'member' CHECK (role IN ('member', 'moderator'));

-- Create index for role queries
CREATE INDEX IF NOT EXISTS idx_board_subscriptions_role ON board_subscriptions(role);

-- ============================================
-- 3. Enforce: User can only moderate ONE community
-- ============================================
-- This is a partial unique index: one moderator role per user across all boards
CREATE UNIQUE INDEX IF NOT EXISTS idx_one_moderator_role_per_user ON board_subscriptions(user_id) WHERE role = 'moderator';

-- ============================================
-- 4. Function to get board members with usernames
-- ============================================
CREATE OR REPLACE FUNCTION get_board_members(board_uuid UUID)
RETURNS TABLE (
  subscription_id UUID,
  user_id UUID,
  username TEXT,
  anon_hash TEXT,
  role TEXT,
  joined_at TIMESTAMPTZ
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    bs.id as subscription_id,
    bs.user_id,
    u.username,
    u.anon_hash,
    bs.role,
    bs.created_at as joined_at
  FROM board_subscriptions bs
  JOIN users u ON bs.user_id = u.id
  WHERE bs.board_id = board_uuid
  ORDER BY 
    CASE WHEN bs.role = 'moderator' THEN 0 ELSE 1 END,
    bs.created_at ASC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 5. Function to change member role
-- ============================================
CREATE OR REPLACE FUNCTION change_member_role(
  target_user_id UUID,
  target_board_id UUID,
  new_role TEXT
)
RETURNS BOOLEAN AS $$
DECLARE
  current_user_sub RECORD;
  target_sub RECORD;
  board_creator_id UUID;
BEGIN
  -- Validate new_role
  IF new_role NOT IN ('member', 'moderator') THEN
    RAISE EXCEPTION 'Invalid role. Must be member or moderator.';
  END IF;
  
  -- Get board creator
  SELECT creator_id INTO board_creator_id FROM boards WHERE id = target_board_id;
  
  -- Get current user's subscription and role
  SELECT * INTO current_user_sub FROM board_subscriptions 
  WHERE user_id = auth.uid() AND board_id = target_board_id;
  
  -- Check if current user is a moderator or the board creator
  IF current_user_sub.role != 'moderator' AND board_creator_id != auth.uid() THEN
    RAISE EXCEPTION 'Only moderators can change member roles.';
  END IF;
  
  -- Get target user's subscription
  SELECT * INTO target_sub FROM board_subscriptions 
  WHERE user_id = target_user_id AND board_id = target_board_id;
  
  IF target_sub IS NULL THEN
    RAISE EXCEPTION 'Target user is not a member of this community.';
  END IF;
  
  -- Prevent changing the creator's role
  IF target_user_id = board_creator_id THEN
    RAISE EXCEPTION 'Cannot change the role of the community creator.';
  END IF;
  
  -- If promoting to moderator, check if user already moderates another community
  IF new_role = 'moderator' THEN
    IF EXISTS (
      SELECT 1 FROM board_subscriptions 
      WHERE user_id = target_user_id 
      AND role = 'moderator' 
      AND board_id != target_board_id
    ) THEN
      RAISE EXCEPTION 'This user already moderates another community. A user can only moderate one community.';
    END IF;
  END IF;
  
  -- Update the role
  UPDATE board_subscriptions 
  SET role = new_role 
  WHERE user_id = target_user_id AND board_id = target_board_id;
  
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 6. Function to create a new board (with creator tracking)
-- ============================================
CREATE OR REPLACE FUNCTION create_board(
  board_slug TEXT,
  board_description TEXT DEFAULT NULL,
  board_sensitive BOOLEAN DEFAULT FALSE
)
RETURNS UUID AS $$
DECLARE
  new_board_id UUID;
  existing_board UUID;
BEGIN
  -- Check if user has already created a board
  SELECT id INTO existing_board FROM boards WHERE creator_id = auth.uid();
  IF existing_board IS NOT NULL THEN
    RAISE EXCEPTION 'You have already created a community. Each user can only create one community.';
  END IF;
  
  -- Check if slug already exists
  IF EXISTS (SELECT 1 FROM boards WHERE slug = board_slug) THEN
    RAISE EXCEPTION 'A community with this name already exists.';
  END IF;
  
  -- Create the board
  INSERT INTO boards (slug, description, is_sensitive, creator_id, member_count)
  VALUES (board_slug, board_description, board_sensitive, auth.uid(), 1)
  RETURNING id INTO new_board_id;
  
  -- Auto-subscribe creator as moderator
  INSERT INTO board_subscriptions (user_id, board_id, role)
  VALUES (auth.uid(), new_board_id, 'moderator');
  
  RETURN new_board_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 7. Function to check if user can create a board
-- ============================================
CREATE OR REPLACE FUNCTION can_user_create_board()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN NOT EXISTS (SELECT 1 FROM boards WHERE creator_id = auth.uid());
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 8. Function to check if user is board moderator
-- ============================================
CREATE OR REPLACE FUNCTION is_board_moderator(board_uuid UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM board_subscriptions 
    WHERE user_id = auth.uid() 
    AND board_id = board_uuid 
    AND role = 'moderator'
  ) OR EXISTS (
    SELECT 1 FROM boards 
    WHERE id = board_uuid 
    AND creator_id = auth.uid()
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 9. Update subscribe_to_board to set default role
-- ============================================
CREATE OR REPLACE FUNCTION subscribe_to_board(uid UUID, bid UUID)
RETURNS void AS $$
BEGIN
  INSERT INTO board_subscriptions (user_id, board_id, role) 
  VALUES (uid, bid, 'member')
  ON CONFLICT (user_id, board_id) DO NOTHING;
  
  UPDATE boards SET member_count = member_count + 1 WHERE id = bid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 10. RLS policies for board_subscriptions role changes
-- ============================================
-- Allow moderators to update roles (need to drop and recreate policy)
DROP POLICY IF EXISTS "Users can manage own subscriptions" ON board_subscriptions;

CREATE POLICY "Users can manage own subscriptions" ON board_subscriptions
  FOR ALL
  USING (
    user_id = auth.uid() OR 
    EXISTS (
      SELECT 1 FROM board_subscriptions bs 
      WHERE bs.user_id = auth.uid() 
      AND bs.board_id = board_subscriptions.board_id 
      AND bs.role = 'moderator'
    ) OR
    EXISTS (
      SELECT 1 FROM boards b 
      WHERE b.id = board_subscriptions.board_id 
      AND b.creator_id = auth.uid()
    )
  );

-- Grant execute on functions
GRANT EXECUTE ON FUNCTION get_board_members(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION change_member_role(UUID, UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION create_board(TEXT, TEXT, BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION can_user_create_board() TO authenticated;
GRANT EXECUTE ON FUNCTION is_board_moderator(UUID) TO authenticated;
