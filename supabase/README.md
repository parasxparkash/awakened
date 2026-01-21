# Starseed Network Database Setup

## Overview

This database schema implements:
- **Zero-Knowledge Authentication**: Password commitments using SHA-256 double hashing
- **User Management**: Username/password signup with secure storage
- **Community Moderation**: Report spam, ban members functionality
- **Post Limits**: 5 posts per day per user
- **Upvote System**: Users can upvote unlimited posts

## Setup Instructions

### 1. Run the Schema

Execute the `schema.sql` file in your Supabase SQL editor:

1. Go to Supabase Dashboard → SQL Editor
2. Copy the contents of `schema.sql`
3. Run the query

### 2. Create Initial Moderator

After the schema is set up, create at least one moderator user:

```sql
-- After a user signs up, promote them to moderator:
UPDATE users 
SET is_moderator = true 
WHERE username = 'your_username';
```

### 3. Reset Daily Post Counts

The `post_count` field tracks daily posts. Set up a scheduled job to reset this at midnight:

```sql
-- Create a function to reset daily post counts
CREATE OR REPLACE FUNCTION reset_daily_post_counts()
RETURNS void AS $$
BEGIN
  UPDATE users SET post_count = 0;
END;
$$ LANGUAGE plpgsql;

-- In Supabase, use pg_cron extension or external scheduler to run this daily
```

### 4. Data Retention & Automatic Cleanup

The system automatically cleans up old data according to retention policies:
- **Messages**: Deleted after **1 week** (7 days)
- **Posts**: Deleted after **3 months** (90 days) unless the thread is **pinned by a moderator**

#### Enable pg_cron Extension

First, enable the pg_cron extension in Supabase:

1. Go to Supabase Dashboard → Database → Extensions
2. Search for `pg_cron` and enable it

#### Schedule Cleanup Jobs

```sql
-- Schedule message cleanup to run daily at 3 AM UTC
SELECT cron.schedule(
  'cleanup-old-messages',
  '0 3 * * *',  -- Every day at 3:00 AM UTC
  $$SELECT cleanup_old_messages()$$
);

-- Schedule post cleanup to run daily at 4 AM UTC
SELECT cron.schedule(
  'cleanup-old-posts',
  '0 4 * * *',  -- Every day at 4:00 AM UTC
  $$SELECT cleanup_old_posts()$$
);

-- Or run both together
SELECT cron.schedule(
  'data-retention-cleanup',
  '0 3 * * *',  -- Every day at 3:00 AM UTC
  $$SELECT run_data_retention_cleanup()$$
);
```

#### Manual Cleanup (if needed)

```sql
-- Run cleanup manually
SELECT * FROM run_data_retention_cleanup();

-- Or run individual cleanup functions
SELECT cleanup_old_messages();  -- Returns count of deleted messages
SELECT cleanup_old_posts();     -- Returns count of deleted posts
```

#### View Scheduled Jobs

```sql
-- List all scheduled cron jobs
SELECT * FROM cron.job;

-- View job run history
SELECT * FROM cron.job_run_details ORDER BY start_time DESC LIMIT 10;
```

#### Unschedule Jobs (if needed)

```sql
-- Remove a scheduled job
SELECT cron.unschedule('cleanup-old-messages');
SELECT cron.unschedule('cleanup-old-posts');
```

## Schema Overview

### Core Tables

| Table | Description |
|-------|-------------|
| `users` | User accounts with ZK password commitments |
| `boards` | Community boards/forums |
| `threads` | Discussion threads within boards |
| `posts` | User posts in threads |
| `pending_posts` | Posts awaiting moderation (sensitive boards) |

### Moderation Tables

| Table | Description |
|-------|-------------|
| `reports` | User-submitted spam reports |
| `bans` | Ban history and records |

### Engagement Tables

| Table | Description |
|-------|-------------|
| `upvotes` | Post upvotes (unlimited per user) |

## Zero-Knowledge Authentication

The authentication system uses a simplified ZK approach:

1. **Signup**: 
   - Generate random salt
   - Create password commitment: `SHA256(SHA256(password + salt))`
   - Store only the commitment and salt (never the password)

2. **Login**:
   - Retrieve user's salt
   - Recompute commitment from entered password
   - Compare with stored commitment

This ensures:
- Password is never transmitted or stored in plain text
- Even if database is compromised, passwords cannot be recovered
- Each user has unique salt preventing rainbow table attacks

## Features

### Post Limits
- Users can post maximum 10 times per day
- `post_count` field tracks daily posts
- Should be reset at midnight via scheduled job

### Upvotes
- Users can upvote any post (unlimited)
- One upvote per user per post
- Toggle behavior (upvote/remove upvote)

### Moderation
- **Report**: Any user can report spam
- **Ban**: Moderators can ban users with reason
- **Hide Posts**: Moderators can hide reported content
- **Approve/Reject**: Moderators review posts on sensitive boards
