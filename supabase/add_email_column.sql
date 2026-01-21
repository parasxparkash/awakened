-- Run this script FIRST to add email column and make other columns nullable
-- This prepares the users table for the seed data

-- Step 1: Add email column if it doesn't exist
ALTER TABLE users ADD COLUMN IF NOT EXISTS email TEXT;

-- Step 2: Make password_commitment nullable (no longer required for Supabase Auth)
ALTER TABLE users ALTER COLUMN password_commitment DROP NOT NULL;

-- Step 3: Make salt nullable (no longer required for Supabase Auth)  
ALTER TABLE users ALTER COLUMN salt DROP NOT NULL;

-- Step 4: Create index on email for faster lookups
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);

-- Verify the changes
SELECT column_name, is_nullable, data_type 
FROM information_schema.columns 
WHERE table_name = 'users' 
ORDER BY ordinal_position;
