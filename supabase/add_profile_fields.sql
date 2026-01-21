-- Add profile fields to users table for starseed type, interests, and settings
-- Run this SQL in your Supabase SQL Editor

-- Add new columns to users table
ALTER TABLE users ADD COLUMN IF NOT EXISTS starseed_type TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS interests TEXT[] DEFAULT '{}';
ALTER TABLE users ADD COLUMN IF NOT EXISTS bio TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS show_starseed_type BOOLEAN DEFAULT TRUE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS show_interests BOOLEAN DEFAULT TRUE;

-- Create index for starseed_type for faster queries
CREATE INDEX IF NOT EXISTS idx_users_starseed_type ON users(starseed_type);

-- Update RLS policy to allow users to update their own profile fields
DROP POLICY IF EXISTS users_update_policy ON users;
CREATE POLICY users_update_policy ON users
  FOR UPDATE USING (auth.uid() = id);
