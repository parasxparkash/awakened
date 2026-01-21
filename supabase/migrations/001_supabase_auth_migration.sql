-- Migration: Switch from custom auth to Supabase Auth
-- This migration updates the users table to work with Supabase Auth

-- ============================================
-- Step 1: Add email column (required for Supabase Auth)
-- ============================================
ALTER TABLE users ADD COLUMN IF NOT EXISTS email TEXT;

-- ============================================
-- Step 2: Update users table to use Supabase Auth user IDs
-- The id column should now reference auth.users(id)
-- ============================================

-- Make password_commitment and salt nullable (no longer required)
ALTER TABLE users ALTER COLUMN password_commitment DROP NOT NULL;
ALTER TABLE users ALTER COLUMN salt DROP NOT NULL;

-- ============================================
-- Step 3: Create index on email for faster lookups
-- ============================================
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);

-- ============================================
-- Step 4: Update RLS policies to work with Supabase Auth
-- ============================================

-- Drop existing policies
DROP POLICY IF EXISTS users_read_policy ON users;
DROP POLICY IF EXISTS users_update_policy ON users;
DROP POLICY IF EXISTS users_insert_policy ON users;

-- Anyone can read user profiles (public data)
CREATE POLICY users_read_policy ON users
  FOR SELECT USING (true);

-- Users can only update their own profile
CREATE POLICY users_update_own_policy ON users
  FOR UPDATE USING (auth.uid() = id);

-- Allow inserts for new users (handled by app after auth signup)
CREATE POLICY users_insert_policy ON users
  FOR INSERT WITH CHECK (auth.uid() = id);

-- ============================================
-- Step 5: Create function to handle new user creation
-- This can be used as a trigger when a user signs up
-- ============================================
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.users (id, email, username, anon_hash, is_moderator, is_banned, post_count)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'username', split_part(NEW.email, '@', 1)),
    substr(md5(NEW.id::text || now()::text), 1, 8),
    false,
    false,
    0
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger for new user signups (optional - can be handled in app)
-- Uncomment if you want automatic user profile creation
-- DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
-- CREATE TRIGGER on_auth_user_created
--   AFTER INSERT ON auth.users
--   FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- ============================================
-- Note: Existing users with custom auth will need to:
-- 1. Sign up again with Supabase Auth using the same email
-- 2. Or migrate their accounts manually
-- ============================================
