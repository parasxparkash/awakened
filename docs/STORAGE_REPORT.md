# Starseed Network - Supabase Storage Report

## Executive Summary

This report analyzes the storage requirements for the Starseed Network application running on Supabase. It covers database storage estimates, recommended text limits, and scaling projections.

---

## 1. Database Schema Overview

### Core Tables

| Table | Primary Data Type | Key Fields |
|-------|------------------|------------|
| `users` | User profiles | username, password_commitment, salt, anon_hash, bio, interests[], starseed_type |
| `boards` | Communities | slug, description |
| `threads` | Discussion threads | title, board_id |
| `posts` | User content | content, anon_hash, tripcode |
| `pending_posts` | Moderation queue | content |
| `upvotes` | Engagement | post_id, user_id |
| `reports` | Content reports | reason, action_taken |
| `bans` | User bans | reason |
| `tags` | Content tags | name |
| `thread_tags` | Tag relationships | thread_id, tag_id |
| `conversations` | DM conversations | last_message |
| `messages` | Direct messages | content |
| `notifications` | User notifications | title, content |
| `board_subscriptions` | User subscriptions | user_id, board_id |

---

## 2. Per-Row Storage Estimates

### Users Table (~1-2 KB per user)

| Field | Type | Estimated Size |
|-------|------|----------------|
| id | UUID | 16 bytes |
| username | TEXT | 20-50 bytes |
| email | TEXT | 30-100 bytes |
| password_commitment | TEXT | 64 bytes (SHA-256 hex) |
| salt | TEXT | 32 bytes |
| public_key | TEXT | 64 bytes (optional) |
| anon_hash | TEXT | 8-16 bytes |
| bio | TEXT | 0-500 bytes |
| starseed_type | TEXT | 20-50 bytes |
| interests | TEXT[] | 50-200 bytes |
| Boolean flags | BOOLEAN × 4 | 4 bytes |
| Timestamps | TIMESTAMPTZ × 3 | 24 bytes |
| Integer fields | INTEGER × 1 | 4 bytes |
| **Total per user** | | **~400-1,100 bytes** |

### Posts Table (~500-5,000 bytes per post)

| Field | Type | Estimated Size |
|-------|------|----------------|
| id | UUID | 16 bytes |
| thread_id | UUID | 16 bytes |
| parent_post_id | UUID | 16 bytes |
| content | TEXT | **200-4,000 bytes** |
| anon_hash | TEXT | 8-16 bytes |
| tripcode | TEXT | 10-20 bytes |
| user_id | UUID | 16 bytes |
| Integer fields | INTEGER × 4 | 16 bytes |
| Boolean flags | BOOLEAN × 2 | 2 bytes |
| Timestamps | TIMESTAMPTZ × 1 | 8 bytes |
| **Total per post** | | **~300-4,200 bytes** |

### Messages Table (~200-1,000 bytes per message)

| Field | Type | Estimated Size |
|-------|------|----------------|
| id | UUID | 16 bytes |
| conversation_id | UUID | 16 bytes |
| sender_hash | TEXT | 8-16 bytes |
| content | TEXT | **100-1,000 bytes** |
| Timestamps | TIMESTAMPTZ × 1 | 8 bytes |
| **Total per message** | | **~150-1,060 bytes** |

### Notifications Table (~200-400 bytes per notification)

| Field | Type | Estimated Size |
|-------|------|----------------|
| id | UUID | 16 bytes |
| user_id | UUID | 16 bytes |
| type | TEXT | 15 bytes |
| title | TEXT | 50-100 bytes |
| content | TEXT | 50-200 bytes |
| reference_id | UUID | 16 bytes |
| reference_type | TEXT | 15 bytes |
| board_slug | TEXT | 20 bytes |
| Boolean + Timestamp | | 9 bytes |
| **Total per notification** | | **~200-400 bytes** |

---

## 3. Recommended Text Limits

### Post Content Limit: **4,000 characters** (Recommended)

**Rationale:**
- Average post is 100-500 characters (social media style)
- Long-form spiritual discussions may need 1,000-2,000 characters
- 4,000 characters allows for detailed experiences/stories
- Balances expressiveness with storage efficiency
- ~4 KB max per post content field

**Comparison:**
| Platform | Character Limit |
|----------|----------------|
| Twitter/X | 280 (basic), 25,000 (premium) |
| Reddit | 40,000 |
| Facebook | 63,206 |
| Discord | 2,000 |
| **Starseed Network** | **4,000** (recommended) |

### Thread Title Limit: **200 characters**

- Allows descriptive titles
- Prevents abuse
- Good for SEO

### Direct Message Limit: **2,000 characters**

- Shorter than posts (conversational)
- Encourages concise communication
- Auto-deleted after 7 days (per your schema)

### Bio Limit: **500 characters**

- Brief personal description
- Enough for spiritual journey summary

### Username Limit: **30 characters**

- Standard across most platforms
- Allows creative spiritual names

---

## 4. Storage Projections

### Small Community (1,000 users)

| Data | Count | Size per Item | Total |
|------|-------|---------------|-------|
| Users | 1,000 | 1 KB | 1 MB |
| Boards | 20 | 500 B | 10 KB |
| Threads | 5,000 | 200 B | 1 MB |
| Posts | 50,000 | 2 KB (avg) | 100 MB |
| Upvotes | 200,000 | 50 B | 10 MB |
| Messages | 100,000 | 500 B | 50 MB |
| Notifications | 50,000 | 300 B | 15 MB |
| Subscriptions | 10,000 | 50 B | 500 KB |
| **Total** | | | **~180 MB** |

### Medium Community (10,000 users)

| Data | Count | Size per Item | Total |
|------|-------|---------------|-------|
| Users | 10,000 | 1 KB | 10 MB |
| Boards | 50 | 500 B | 25 KB |
| Threads | 50,000 | 200 B | 10 MB |
| Posts | 500,000 | 2 KB (avg) | 1 GB |
| Upvotes | 2,000,000 | 50 B | 100 MB |
| Messages | 1,000,000 | 500 B | 500 MB |
| Notifications | 500,000 | 300 B | 150 MB |
| Subscriptions | 100,000 | 50 B | 5 MB |
| **Total** | | | **~1.8 GB** |

### Large Community (100,000 users)

| Data | Count | Size per Item | Total |
|------|-------|---------------|-------|
| Users | 100,000 | 1 KB | 100 MB |
| Boards | 200 | 500 B | 100 KB |
| Threads | 500,000 | 200 B | 100 MB |
| Posts | 5,000,000 | 2 KB (avg) | 10 GB |
| Upvotes | 20,000,000 | 50 B | 1 GB |
| Messages | 10,000,000 | 500 B | 5 GB |
| Notifications | 5,000,000 | 300 B | 1.5 GB |
| Subscriptions | 1,000,000 | 50 B | 50 MB |
| **Total** | | | **~18 GB** |

---

## 5. Supabase Plan Recommendations

### Free Tier (500 MB Database)
- **Suitable for:** Development, testing, up to ~500 users
- **Limitations:** 500 MB database, 1 GB file storage

### Pro Plan ($25/month - 8 GB Database)
- **Suitable for:** Small to medium communities (1,000-10,000 users)
- **Includes:** 8 GB database, 100 GB file storage
- **Recommendation:** Start here for production

### Team Plan ($599/month - 16+ GB Database)
- **Suitable for:** Large communities (50,000+ users)
- **Includes:** More storage, priority support

### Storage Add-ons
- Additional database storage: ~$0.125/GB/month
- Additional file storage: ~$0.021/GB/month

---

## 6. Data Retention Impact (Built-in Cleanup)

Your schema already includes automatic cleanup functions:

| Data Type | Retention Period | Storage Savings |
|-----------|-----------------|-----------------|
| Messages | 7 days | ~70% reduction in messages table |
| Posts (non-pinned) | 3 months | ~75% reduction in posts table |
| Notifications | 30 days | ~90% reduction in notifications |

**With Retention Applied (10,000 users):**

| Before Retention | After Retention | Savings |
|-----------------|-----------------|---------|
| 1.8 GB | ~600 MB | 67% |

---

## 7. Optimization Recommendations

### 1. Implement Character Limits in Application

```typescript
// Recommended limits
const LIMITS = {
  POST_CONTENT: 4000,      // Main posts
  THREAD_TITLE: 200,       // Thread titles
  DM_CONTENT: 2000,        // Direct messages
  BIO: 500,                // User bio
  USERNAME: 30,            // Username
  REPORT_REASON: 500,      // Report reasons
  BAN_REASON: 500,         // Ban reasons
};
```

### 2. Add Database Constraints

```sql
-- Add CHECK constraints for text limits
ALTER TABLE posts ADD CONSTRAINT posts_content_length 
  CHECK (char_length(content) <= 4000);

ALTER TABLE threads ADD CONSTRAINT threads_title_length 
  CHECK (char_length(title) <= 200);

ALTER TABLE messages ADD CONSTRAINT messages_content_length 
  CHECK (char_length(content) <= 2000);

ALTER TABLE users ADD CONSTRAINT users_bio_length 
  CHECK (bio IS NULL OR char_length(bio) <= 500);

ALTER TABLE users ADD CONSTRAINT users_username_length 
  CHECK (char_length(username) <= 30);
```

### 3. Schedule Data Cleanup

```sql
-- Run weekly via pg_cron or Supabase Edge Function
SELECT run_data_retention_cleanup();
SELECT cleanup_old_notifications();
```

### 4. Monitor Table Sizes

```sql
-- Query to check table sizes
SELECT 
  relname as table_name,
  pg_size_pretty(pg_total_relation_size(relid)) as total_size,
  pg_size_pretty(pg_relation_size(relid)) as data_size,
  pg_size_pretty(pg_indexes_size(relid)) as index_size
FROM pg_catalog.pg_statio_user_tables
ORDER BY pg_total_relation_size(relid) DESC;
```

---

## 8. Index Storage Overhead

Your schema includes these indexes (additional ~20-30% storage):

| Table | Index | Purpose |
|-------|-------|---------|
| users | username, anon_hash, starseed_type | Fast lookups |
| posts | thread_id, user_id, anon_hash, parent_post_id, depth | Query performance |
| threads | board_id | Board filtering |
| upvotes | post_id, user_id | Vote checking |
| reports | status, post_id | Moderation queue |
| notifications | user_id, is_read, created_at | User inbox |
| board_subscriptions | user_id, board_id | Feed queries |

---

## 9. Summary & Recommendations

| Metric | Recommendation |
|--------|----------------|
| **Post content limit** | 4,000 characters |
| **DM content limit** | 2,000 characters |
| **Thread title limit** | 200 characters |
| **Bio limit** | 500 characters |
| **Starting plan** | Supabase Pro ($25/month) |
| **Expected storage (10K users)** | ~600 MB with retention |
| **Upgrade trigger** | When approaching 6 GB |

### Cost Projection

| Users | Monthly Storage | Recommended Plan | Monthly Cost |
|-------|-----------------|------------------|--------------|
| 0-500 | <500 MB | Free | $0 |
| 500-5,000 | 500 MB - 2 GB | Pro | $25 |
| 5,000-20,000 | 2 GB - 5 GB | Pro | $25 |
| 20,000-50,000 | 5 GB - 10 GB | Pro + Storage | $30-40 |
| 50,000+ | 10+ GB | Team | $599+ |

---

## 10. File/Media Storage (Future Consideration)

If you add image uploads:

| Feature | Estimated Size | Impact |
|---------|---------------|--------|
| Profile avatars | 50-200 KB each | +50-200 MB per 1K users |
| Post images | 200 KB - 2 MB each | +2-20 GB per 10K posts |
| Attachment storage | Variable | Consider Supabase Storage |

**Recommendation:** Keep current text-only design for initial launch. Add media storage later with proper compression and size limits.

---

*Report generated: January 2026*
*Based on Starseed Network schema v1.0*
