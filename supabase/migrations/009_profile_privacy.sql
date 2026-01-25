-- Add profile privacy and social fields
-- Run this SQL in your Supabase SQL Editor

-- Add new columns to users table
ALTER TABLE users ADD COLUMN IF NOT EXISTS show_username BOOLEAN DEFAULT TRUE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_public BOOLEAN DEFAULT TRUE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS social_handle TEXT;

-- Create index for is_public for faster queries
CREATE INDEX IF NOT EXISTS idx_users_is_public ON users(is_public);

-- Add check constraint to ensure social_handle is not empty if provided
ALTER TABLE users ADD CONSTRAINT check_social_handle_length CHECK (
  social_handle IS NULL OR (LENGTH(TRIM(social_handle)) > 0 AND LENGTH(TRIM(social_handle)) <= 100)
);
