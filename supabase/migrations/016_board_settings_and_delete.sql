-- Migration: Board Settings and Delete
-- Adds functions for board creators to manage board settings and delete boards

-- ============================================
-- 1. Function to check if user is board creator
-- ============================================
CREATE OR REPLACE FUNCTION is_board_creator(board_uuid UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM boards 
    WHERE id = board_uuid 
    AND creator_id = auth.uid()
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 2. Function to update board settings
-- ============================================
-- Only board creator can update board settings
CREATE OR REPLACE FUNCTION update_board_settings(
  p_board_id UUID,
  p_description TEXT DEFAULT NULL,
  p_is_sensitive BOOLEAN DEFAULT NULL
)
RETURNS void AS $$
DECLARE
  board_creator_id UUID;
BEGIN
  -- Get board creator
  SELECT creator_id INTO board_creator_id FROM boards WHERE id = p_board_id;
  
  IF board_creator_id IS NULL THEN
    RAISE EXCEPTION 'Board not found.';
  END IF;
  
  -- Only creator can update settings
  IF board_creator_id != auth.uid() THEN
    RAISE EXCEPTION 'Only the board creator can update board settings.';
  END IF;
  
  -- Update only provided fields
  UPDATE boards
  SET 
    description = COALESCE(p_description, description),
    is_sensitive = COALESCE(p_is_sensitive, is_sensitive)
  WHERE id = p_board_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 3. Function to delete board
-- ============================================
-- Only board creator can delete the board
-- This will cascade delete threads, posts, and subscriptions
CREATE OR REPLACE FUNCTION delete_board(p_board_id UUID)
RETURNS void AS $$
DECLARE
  board_creator_id UUID;
BEGIN
  -- Get board creator
  SELECT creator_id INTO board_creator_id FROM boards WHERE id = p_board_id;
  
  IF board_creator_id IS NULL THEN
    RAISE EXCEPTION 'Board not found.';
  END IF;
  
  -- Only creator can delete board
  IF board_creator_id != auth.uid() THEN
    RAISE EXCEPTION 'Only the board creator can delete the board.';
  END IF;
  
  -- Delete board (cascade will handle threads, posts, subscriptions)
  DELETE FROM boards WHERE id = p_board_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grants
GRANT EXECUTE ON FUNCTION is_board_creator(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION update_board_settings(UUID, TEXT, BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION delete_board(UUID) TO authenticated;
