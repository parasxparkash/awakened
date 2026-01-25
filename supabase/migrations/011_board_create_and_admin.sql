-- Board creation: add members by username.
-- Board admin: remove member, delete post, delete thread.

-- ============================================
-- 1. add_board_member_by_username
-- ============================================
-- Creator/moderator adds a member by username when creating or managing a board.
CREATE OR REPLACE FUNCTION add_board_member_by_username(p_username TEXT, p_board_id UUID)
RETURNS void AS $$
DECLARE
  target_uid UUID;
  board_creator_id UUID;
  caller_role TEXT;
  rows_inserted INTEGER;
BEGIN
  IF p_username IS NULL OR trim(p_username) = '' OR p_board_id IS NULL THEN
    RAISE EXCEPTION 'Username and board ID are required.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM boards WHERE id = p_board_id) THEN
    RAISE EXCEPTION 'Board not found.';
  END IF;

  SELECT creator_id INTO board_creator_id FROM boards WHERE id = p_board_id;

  SELECT bs.role INTO caller_role
  FROM board_subscriptions bs
  WHERE bs.user_id = auth.uid() AND bs.board_id = p_board_id;

  IF (board_creator_id IS NULL OR board_creator_id != auth.uid()) AND (caller_role IS NULL OR caller_role != 'moderator') THEN
    RAISE EXCEPTION 'Only the board creator or a moderator can add members.';
  END IF;

  SELECT id INTO target_uid FROM users WHERE lower(username) = lower(trim(p_username));
  IF target_uid IS NULL THEN
    RAISE EXCEPTION 'User "%" not found.', p_username;
  END IF;

  INSERT INTO board_subscriptions (user_id, board_id, role)
  VALUES (target_uid, p_board_id, 'member')
  ON CONFLICT (user_id, board_id) DO NOTHING;

  GET DIAGNOSTICS rows_inserted = ROW_COUNT;
  IF rows_inserted > 0 THEN
    UPDATE boards SET member_count = member_count + 1 WHERE id = p_board_id;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 2. remove_board_member
-- ============================================
-- Moderator/creator removes a member. Cannot remove the creator.
CREATE OR REPLACE FUNCTION remove_board_member(target_user_id UUID, p_board_id UUID)
RETURNS void AS $$
DECLARE
  board_creator_id UUID;
  is_mod BOOLEAN;
  rows_deleted INTEGER;
BEGIN
  SELECT creator_id INTO board_creator_id FROM boards WHERE id = p_board_id;
  IF board_creator_id IS NULL THEN
    RAISE EXCEPTION 'Board not found.';
  END IF;

  IF target_user_id = board_creator_id THEN
    RAISE EXCEPTION 'Cannot remove the board creator.';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM board_subscriptions bs
    WHERE bs.user_id = auth.uid() AND bs.board_id = p_board_id AND bs.role = 'moderator'
  ) OR (board_creator_id = auth.uid()) INTO is_mod;

  IF NOT is_mod THEN
    RAISE EXCEPTION 'Only moderators can remove members.';
  END IF;

  DELETE FROM board_subscriptions
  WHERE user_id = target_user_id AND board_id = p_board_id;

  GET DIAGNOSTICS rows_deleted = ROW_COUNT;
  IF rows_deleted > 0 THEN
    UPDATE boards SET member_count = GREATEST(member_count - 1, 0) WHERE id = p_board_id;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 3. delete_post_as_mod
-- ============================================
-- Board moderator deletes a post (e.g. in a thread). Checks board mod via thread -> board.
CREATE OR REPLACE FUNCTION delete_post_as_mod(p_post_id UUID)
RETURNS void AS $$
DECLARE
  t_board_id UUID;
  is_mod BOOLEAN;
BEGIN
  SELECT t.board_id INTO t_board_id
  FROM posts p
  JOIN threads t ON t.id = p.thread_id
  WHERE p.id = p_post_id;

  IF t_board_id IS NULL THEN
    RAISE EXCEPTION 'Post or thread not found.';
  END IF;

  SELECT is_board_moderator(t_board_id) INTO is_mod;
  IF NOT is_mod THEN
    RAISE EXCEPTION 'Only board moderators can delete posts in this board.';
  END IF;

  DELETE FROM posts WHERE id = p_post_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 4. delete_thread_as_mod
-- ============================================
-- Board moderator deletes a thread (and its posts via cascade).
CREATE OR REPLACE FUNCTION delete_thread_as_mod(p_thread_id UUID)
RETURNS void AS $$
DECLARE
  t_board_id UUID;
  is_mod BOOLEAN;
BEGIN
  SELECT board_id INTO t_board_id FROM threads WHERE id = p_thread_id;
  IF t_board_id IS NULL THEN
    RAISE EXCEPTION 'Thread not found.';
  END IF;

  SELECT is_board_moderator(t_board_id) INTO is_mod;
  IF NOT is_mod THEN
    RAISE EXCEPTION 'Only board moderators can delete threads in this board.';
  END IF;

  DELETE FROM threads WHERE id = p_thread_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- 5. pin_thread_as_mod
-- ============================================
-- Board moderator pins/unpins a thread. Checks board mod via thread -> board.
CREATE OR REPLACE FUNCTION pin_thread_as_mod(p_thread_id UUID, p_pinned BOOLEAN)
RETURNS void AS $$
DECLARE
  t_board_id UUID;
  is_mod BOOLEAN;
BEGIN
  SELECT board_id INTO t_board_id FROM threads WHERE id = p_thread_id;
  IF t_board_id IS NULL THEN
    RAISE EXCEPTION 'Thread not found.';
  END IF;

  SELECT is_board_moderator(t_board_id) INTO is_mod;
  IF NOT is_mod THEN
    RAISE EXCEPTION 'Only board moderators can pin threads in this board.';
  END IF;

  UPDATE threads SET pinned = p_pinned WHERE id = p_thread_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grants
GRANT EXECUTE ON FUNCTION add_board_member_by_username(TEXT, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION remove_board_member(UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION delete_post_as_mod(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION delete_thread_as_mod(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION pin_thread_as_mod(UUID, BOOLEAN) TO authenticated;
