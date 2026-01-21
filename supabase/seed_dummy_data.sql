-- Seed Dummy Data for UI Testing
-- This script creates 10 users, 20 threads, and 15 posts per thread

-- ============================================
-- DUMMY USERS (10 users)
-- ============================================
-- Note: These are for the public.users table only
-- For actual login, users need to be created in Supabase Auth first
-- Password hashes below are SHA-256 commitments (not actual passwords)

-- User credentials list:
-- 1. paras_parkash / bilal666verma
-- 2. cosmic_wanderer / starlight123
-- 3. light_seeker / awakening456
-- 4. astral_traveler / cosmos789
-- 5. energy_healer / healing321
-- 6. dream_walker / dreams654
-- 7. soul_guide / spirit987
-- 8. star_child / universe111
-- 9. moon_dancer / lunar222
-- 10. sun_warrior / solar333

-- First, add email column if it doesn't exist
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'users' AND column_name = 'email') THEN
    ALTER TABLE users ADD COLUMN email TEXT;
  END IF;
END $$;

-- Make password_commitment and salt nullable if they aren't already
DO $$
BEGIN
  ALTER TABLE users ALTER COLUMN password_commitment DROP NOT NULL;
EXCEPTION
  WHEN others THEN NULL;
END $$;

DO $$
BEGIN
  ALTER TABLE users ALTER COLUMN salt DROP NOT NULL;
EXCEPTION
  WHEN others THEN NULL;
END $$;

-- Make username nullable temporarily for conflict handling
DO $$
BEGIN
  ALTER TABLE users ALTER COLUMN anon_hash DROP NOT NULL;
EXCEPTION
  WHEN others THEN NULL;
END $$;

INSERT INTO users (id, username, email, anon_hash, is_moderator, is_banned, post_count, created_at)
VALUES 
  ('11111111-1111-1111-1111-111111111111', 'paras_parkash', 'paras@example.com', 'a1b2c3d4', true, false, 0, NOW() - INTERVAL '30 days'),
  ('22222222-2222-2222-2222-222222222222', 'cosmic_wanderer', 'cosmic@example.com', 'e5f6g7h8', false, false, 0, NOW() - INTERVAL '28 days'),
  ('33333333-3333-3333-3333-333333333333', 'light_seeker', 'light@example.com', 'i9j0k1l2', false, false, 0, NOW() - INTERVAL '25 days'),
  ('44444444-4444-4444-4444-444444444444', 'astral_traveler', 'astral@example.com', 'm3n4o5p6', false, false, 0, NOW() - INTERVAL '22 days'),
  ('55555555-5555-5555-5555-555555555555', 'energy_healer', 'energy@example.com', 'q7r8s9t0', false, false, 0, NOW() - INTERVAL '20 days'),
  ('66666666-6666-6666-6666-666666666666', 'dream_walker', 'dream@example.com', 'u1v2w3x4', false, false, 0, NOW() - INTERVAL '18 days'),
  ('77777777-7777-7777-7777-777777777777', 'soul_guide', 'soul@example.com', 'y5z6a7b8', false, false, 0, NOW() - INTERVAL '15 days'),
  ('88888888-8888-8888-8888-888888888888', 'star_child', 'star@example.com', 'c9d0e1f2', false, false, 0, NOW() - INTERVAL '12 days'),
  ('99999999-9999-9999-9999-999999999999', 'moon_dancer', 'moon@example.com', 'g3h4i5j6', false, false, 0, NOW() - INTERVAL '10 days'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'sun_warrior', 'sun@example.com', 'k7l8m9n0', false, false, 0, NOW() - INTERVAL '5 days')
ON CONFLICT (id) DO UPDATE SET username = EXCLUDED.username, email = EXCLUDED.email;

-- ============================================
-- ENSURE BOARDS EXIST
-- ============================================
INSERT INTO boards (id, slug, description, member_count, is_sensitive, created_at)
VALUES 
  ('b0000001-0000-0000-0000-000000000001'::uuid, 'awakening', 'Spiritual awakening journeys and experiences', 1247, false, NOW() - INTERVAL '60 days'),
  ('b0000002-0000-0000-0000-000000000002'::uuid, 'meditation', 'Mindfulness and meditation practices', 892, false, NOW() - INTERVAL '60 days'),
  ('b0000003-0000-0000-0000-000000000003'::uuid, 'consciousness', 'Expanding awareness and consciousness', 756, false, NOW() - INTERVAL '60 days'),
  ('b0000004-0000-0000-0000-000000000004'::uuid, 'energy', 'Energy work and healing techniques', 634, false, NOW() - INTERVAL '60 days'),
  ('b0000005-0000-0000-0000-000000000005'::uuid, 'dreams', 'Dream interpretation and lucid dreaming', 521, false, NOW() - INTERVAL '60 days'),
  ('b0000006-0000-0000-0000-000000000006'::uuid, 'cosmos', 'Cosmic connections and star origins', 489, false, NOW() - INTERVAL '60 days')
ON CONFLICT (slug) DO UPDATE SET description = EXCLUDED.description;

-- ============================================
-- THREADS (20 threads across different boards)
-- ============================================
INSERT INTO threads (id, board_id, title, pinned, created_at, user_id)
VALUES 
  -- Awakening board (4 threads)
  ('a0000001-0000-0000-0000-000000000001'::uuid, 'b0000001-0000-0000-0000-000000000001'::uuid, 'My First Spiritual Awakening Experience', true, NOW() - INTERVAL '29 days', '11111111-1111-1111-1111-111111111111'),
  ('a0000002-0000-0000-0000-000000000002'::uuid, 'b0000001-0000-0000-0000-000000000001'::uuid, 'Signs You Are Going Through an Awakening', false, NOW() - INTERVAL '25 days', '22222222-2222-2222-2222-222222222222'),
  ('a0000003-0000-0000-0000-000000000003'::uuid, 'b0000001-0000-0000-0000-000000000001'::uuid, 'Dark Night of the Soul - Share Your Story', false, NOW() - INTERVAL '20 days', '33333333-3333-3333-3333-333333333333'),
  ('a0000004-0000-0000-0000-000000000004'::uuid, 'b0000001-0000-0000-0000-000000000001'::uuid, 'How to Navigate Spiritual Awakening Symptoms', false, NOW() - INTERVAL '15 days', '44444444-4444-4444-4444-444444444444'),
  
  -- Meditation board (4 threads)
  ('a0000005-0000-0000-0000-000000000005'::uuid, 'b0000002-0000-0000-0000-000000000002'::uuid, 'Best Meditation Techniques for Beginners', true, NOW() - INTERVAL '27 days', '55555555-5555-5555-5555-555555555555'),
  ('a0000006-0000-0000-0000-000000000006'::uuid, 'b0000002-0000-0000-0000-000000000002'::uuid, 'Experiences During Deep Meditation', false, NOW() - INTERVAL '22 days', '66666666-6666-6666-6666-666666666666'),
  ('a0000007-0000-0000-0000-000000000007'::uuid, 'b0000002-0000-0000-0000-000000000002'::uuid, 'Third Eye Meditation - What Did You See?', false, NOW() - INTERVAL '18 days', '77777777-7777-7777-7777-777777777777'),
  ('a0000008-0000-0000-0000-000000000008'::uuid, 'b0000002-0000-0000-0000-000000000002'::uuid, 'Meditation Music Recommendations', false, NOW() - INTERVAL '10 days', '88888888-8888-8888-8888-888888888888'),
  
  -- Consciousness board (3 threads)
  ('a0000009-0000-0000-0000-000000000009'::uuid, 'b0000003-0000-0000-0000-000000000003'::uuid, 'What is Higher Consciousness?', true, NOW() - INTERVAL '26 days', '99999999-9999-9999-9999-999999999999'),
  ('a0000010-0000-0000-0000-000000000010'::uuid, 'b0000003-0000-0000-0000-000000000003'::uuid, 'Exploring Different Dimensions of Reality', false, NOW() - INTERVAL '19 days', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  ('a0000011-0000-0000-0000-000000000011'::uuid, 'b0000003-0000-0000-0000-000000000003'::uuid, 'The Collective Consciousness Shift', false, NOW() - INTERVAL '12 days', '11111111-1111-1111-1111-111111111111'),
  
  -- Energy board (3 threads)
  ('a0000012-0000-0000-0000-000000000012'::uuid, 'b0000004-0000-0000-0000-000000000004'::uuid, 'How to Feel and Work with Energy', true, NOW() - INTERVAL '24 days', '22222222-2222-2222-2222-222222222222'),
  ('a0000013-0000-0000-0000-000000000013'::uuid, 'b0000004-0000-0000-0000-000000000004'::uuid, 'Chakra Healing Experiences', false, NOW() - INTERVAL '17 days', '33333333-3333-3333-3333-333333333333'),
  ('a0000014-0000-0000-0000-000000000014'::uuid, 'b0000004-0000-0000-0000-000000000004'::uuid, 'Reiki and Energy Healing Discussion', false, NOW() - INTERVAL '8 days', '44444444-4444-4444-4444-444444444444'),
  
  -- Dreams board (3 threads)
  ('a0000015-0000-0000-0000-000000000015'::uuid, 'b0000005-0000-0000-0000-000000000005'::uuid, 'Lucid Dreaming Techniques That Work', true, NOW() - INTERVAL '23 days', '55555555-5555-5555-5555-555555555555'),
  ('a0000016-0000-0000-0000-000000000016'::uuid, 'b0000005-0000-0000-0000-000000000005'::uuid, 'Recurring Dreams - What Do They Mean?', false, NOW() - INTERVAL '14 days', '66666666-6666-6666-6666-666666666666'),
  ('a0000017-0000-0000-0000-000000000017'::uuid, 'b0000005-0000-0000-0000-000000000005'::uuid, 'Astral Projection vs Lucid Dreaming', false, NOW() - INTERVAL '6 days', '77777777-7777-7777-7777-777777777777'),
  
  -- Cosmos board (3 threads)
  ('a0000018-0000-0000-0000-000000000018'::uuid, 'b0000006-0000-0000-0000-000000000006'::uuid, 'Starseed Origins - Where Are You From?', true, NOW() - INTERVAL '21 days', '88888888-8888-8888-8888-888888888888'),
  ('a0000019-0000-0000-0000-000000000019'::uuid, 'b0000006-0000-0000-0000-000000000006'::uuid, 'Pleiadian vs Sirian vs Arcturian Traits', false, NOW() - INTERVAL '11 days', '99999999-9999-9999-9999-999999999999'),
  ('a0000020-0000-0000-0000-000000000020'::uuid, 'b0000006-0000-0000-0000-000000000006'::uuid, 'Messages from the Cosmos', false, NOW() - INTERVAL '3 days', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa')
ON CONFLICT (id) DO NOTHING;

-- ============================================
-- POSTS (15 posts per thread = 300 total posts)
-- ============================================

-- Function to generate posts for each thread
DO $$
DECLARE
  thread_record RECORD;
  user_ids UUID[] := ARRAY[
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    '33333333-3333-3333-3333-333333333333',
    '44444444-4444-4444-4444-444444444444',
    '55555555-5555-5555-5555-555555555555',
    '66666666-6666-6666-6666-666666666666',
    '77777777-7777-7777-7777-777777777777',
    '88888888-8888-8888-8888-888888888888',
    '99999999-9999-9999-9999-999999999999',
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ];
  anon_hashes TEXT[] := ARRAY['a1b2c3d4', 'e5f6g7h8', 'i9j0k1l2', 'm3n4o5p6', 'q7r8s9t0', 'u1v2w3x4', 'y5z6a7b8', 'c9d0e1f2', 'g3h4i5j6', 'k7l8m9n0'];
  post_contents TEXT[] := ARRAY[
    'This resonates so deeply with my own experience. Thank you for sharing!',
    'I had a similar experience during my awakening. The synchronicities were incredible.',
    'Has anyone else noticed increased sensitivity to energy after this?',
    'The vibrations I feel during meditation have been getting stronger lately.',
    'I think we are all connected on a deeper level than we realize.',
    'This is exactly what I needed to read today. The universe works in mysterious ways.',
    'My third eye has been tingling a lot recently. Anyone else experiencing this?',
    'The downloads I have been receiving are intense. So much information coming through.',
    'I feel like I am finally remembering who I truly am. It is both scary and beautiful.',
    'The collective is definitely shifting. I can feel it in my daily interactions.',
    'Love and light to everyone on this journey. We are all in this together.',
    'Thank you for creating this space. It helps to know others understand.',
    'My dreams have been prophetic lately. Anyone else having vivid dreams?',
    'The energy on the planet right now is unlike anything I have felt before.',
    'I am grateful for this community. You all help me feel less alone in this.',
    'The ascension symptoms have been intense but I know it is for our highest good.',
    'Sending healing energy to all who need it right now.',
    'This post gave me chills. Truth always resonates at a cellular level.',
    'I have been seeing 11:11 everywhere. The signs are getting stronger.',
    'The veil is definitely thinning. I can feel the other dimensions now.'
  ];
  i INTEGER;
  selected_user_idx INTEGER;
  selected_content_idx INTEGER;
  post_time TIMESTAMPTZ;
  parent_id UUID;
  new_post_id UUID;
BEGIN
  -- Loop through each thread
  FOR thread_record IN SELECT id, created_at FROM threads WHERE id::text LIKE 'a0000%' LOOP
    -- Create 15 posts for each thread
    FOR i IN 1..15 LOOP
      -- Select random user and content
      selected_user_idx := (i % 10) + 1;
      selected_content_idx := ((i + (floor(random() * 20))::int) % 20) + 1;
      
      -- Calculate post time (spread over the thread's lifetime)
      post_time := thread_record.created_at + (i * INTERVAL '1 day' * random());
      
      -- First 5 posts are root posts, rest are replies
      IF i <= 5 THEN
        parent_id := NULL;
      ELSE
        -- Reply to a random earlier post in this thread
        SELECT id INTO parent_id FROM posts 
        WHERE thread_id = thread_record.id 
        ORDER BY random() 
        LIMIT 1;
      END IF;
      
      new_post_id := gen_random_uuid();
      
      INSERT INTO posts (id, thread_id, parent_post_id, content, anon_hash, user_id, upvote_count, reply_count, depth, is_reported, is_hidden, created_at)
      VALUES (
        new_post_id,
        thread_record.id,
        parent_id,
        post_contents[selected_content_idx],
        anon_hashes[selected_user_idx],
        user_ids[selected_user_idx],
        floor(random() * 50)::int,  -- Random upvotes 0-49
        0,  -- reply_count will be updated by triggers
        CASE WHEN parent_id IS NULL THEN 0 ELSE 1 END,
        false,
        false,
        post_time
      )
      ON CONFLICT DO NOTHING;
    END LOOP;
  END LOOP;
END $$;

-- ============================================
-- UPDATE REPLY COUNTS
-- ============================================
UPDATE posts p
SET reply_count = (
  SELECT COUNT(*) FROM posts replies WHERE replies.parent_post_id = p.id
)
WHERE p.id IN (SELECT DISTINCT parent_post_id FROM posts WHERE parent_post_id IS NOT NULL);

-- ============================================
-- UPDATE USER POST COUNTS
-- ============================================
UPDATE users u
SET post_count = (
  SELECT COUNT(*) FROM posts p WHERE p.user_id = u.id
)
WHERE u.id IN (SELECT DISTINCT user_id FROM posts WHERE user_id IS NOT NULL);

-- ============================================
-- ADD SOME TAGS (delete existing first to ensure consistent IDs)
-- ============================================
DELETE FROM tags WHERE name IN ('awakening', 'meditation', 'energy', 'lightworker', 'consciousness', 'starseed', 'ascension', 'healing', 'thirdeye', 'spirituality');

INSERT INTO tags (id, name, usage_count)
VALUES 
  ('c0000001-0000-0000-0000-000000000001'::uuid, 'awakening', 342),
  ('c0000002-0000-0000-0000-000000000002'::uuid, 'meditation', 287),
  ('c0000003-0000-0000-0000-000000000003'::uuid, 'energy', 231),
  ('c0000004-0000-0000-0000-000000000004'::uuid, 'lightworker', 198),
  ('c0000005-0000-0000-0000-000000000005'::uuid, 'consciousness', 176),
  ('c0000006-0000-0000-0000-000000000006'::uuid, 'starseed', 154),
  ('c0000007-0000-0000-0000-000000000007'::uuid, 'ascension', 132),
  ('c0000008-0000-0000-0000-000000000008'::uuid, 'healing', 121),
  ('c0000009-0000-0000-0000-000000000009'::uuid, 'thirdeye', 98),
  ('c0000010-0000-0000-0000-000000000010'::uuid, 'spirituality', 89)
ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, usage_count = EXCLUDED.usage_count;

-- ============================================
-- CREATE THREAD_TAGS TABLE IF NOT EXISTS
-- ============================================
CREATE TABLE IF NOT EXISTS thread_tags (
  thread_id UUID REFERENCES threads(id) ON DELETE CASCADE,
  tag_id UUID REFERENCES tags(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (thread_id, tag_id)
);

-- ============================================
-- LINK THREADS TO TAGS
-- ============================================
INSERT INTO thread_tags (thread_id, tag_id)
VALUES 
  -- Awakening board threads -> awakening, spirituality, ascension tags
  ('a0000001-0000-0000-0000-000000000001'::uuid, 'c0000001-0000-0000-0000-000000000001'::uuid),
  ('a0000001-0000-0000-0000-000000000001'::uuid, 'c0000010-0000-0000-0000-000000000010'::uuid),
  ('a0000002-0000-0000-0000-000000000002'::uuid, 'c0000001-0000-0000-0000-000000000001'::uuid),
  ('a0000002-0000-0000-0000-000000000002'::uuid, 'c0000007-0000-0000-0000-000000000007'::uuid),
  ('a0000003-0000-0000-0000-000000000003'::uuid, 'c0000001-0000-0000-0000-000000000001'::uuid),
  ('a0000003-0000-0000-0000-000000000003'::uuid, 'c0000010-0000-0000-0000-000000000010'::uuid),
  ('a0000004-0000-0000-0000-000000000004'::uuid, 'c0000001-0000-0000-0000-000000000001'::uuid),
  ('a0000004-0000-0000-0000-000000000004'::uuid, 'c0000008-0000-0000-0000-000000000008'::uuid),
  
  -- Meditation board threads -> meditation, thirdeye, consciousness tags
  ('a0000005-0000-0000-0000-000000000005'::uuid, 'c0000002-0000-0000-0000-000000000002'::uuid),
  ('a0000005-0000-0000-0000-000000000005'::uuid, 'c0000010-0000-0000-0000-000000000010'::uuid),
  ('a0000006-0000-0000-0000-000000000006'::uuid, 'c0000002-0000-0000-0000-000000000002'::uuid),
  ('a0000006-0000-0000-0000-000000000006'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000007-0000-0000-0000-000000000007'::uuid, 'c0000002-0000-0000-0000-000000000002'::uuid),
  ('a0000007-0000-0000-0000-000000000007'::uuid, 'c0000009-0000-0000-0000-000000000009'::uuid),
  ('a0000008-0000-0000-0000-000000000008'::uuid, 'c0000002-0000-0000-0000-000000000002'::uuid),
  
  -- Consciousness board threads -> consciousness, awakening, ascension tags
  ('a0000009-0000-0000-0000-000000000009'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000009-0000-0000-0000-000000000009'::uuid, 'c0000010-0000-0000-0000-000000000010'::uuid),
  ('a0000010-0000-0000-0000-000000000010'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000010-0000-0000-0000-000000000010'::uuid, 'c0000007-0000-0000-0000-000000000007'::uuid),
  ('a0000011-0000-0000-0000-000000000011'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000011-0000-0000-0000-000000000011'::uuid, 'c0000001-0000-0000-0000-000000000001'::uuid),
  
  -- Energy board threads -> energy, healing, lightworker tags
  ('a0000012-0000-0000-0000-000000000012'::uuid, 'c0000003-0000-0000-0000-000000000003'::uuid),
  ('a0000012-0000-0000-0000-000000000012'::uuid, 'c0000004-0000-0000-0000-000000000004'::uuid),
  ('a0000013-0000-0000-0000-000000000013'::uuid, 'c0000003-0000-0000-0000-000000000003'::uuid),
  ('a0000013-0000-0000-0000-000000000013'::uuid, 'c0000008-0000-0000-0000-000000000008'::uuid),
  ('a0000014-0000-0000-0000-000000000014'::uuid, 'c0000003-0000-0000-0000-000000000003'::uuid),
  ('a0000014-0000-0000-0000-000000000014'::uuid, 'c0000008-0000-0000-0000-000000000008'::uuid),
  
  -- Dreams board threads -> consciousness, thirdeye tags
  ('a0000015-0000-0000-0000-000000000015'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000015-0000-0000-0000-000000000015'::uuid, 'c0000009-0000-0000-0000-000000000009'::uuid),
  ('a0000016-0000-0000-0000-000000000016'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000017-0000-0000-0000-000000000017'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid),
  ('a0000017-0000-0000-0000-000000000017'::uuid, 'c0000009-0000-0000-0000-000000000009'::uuid),
  
  -- Cosmos board threads -> starseed, consciousness, spirituality tags
  ('a0000018-0000-0000-0000-000000000018'::uuid, 'c0000006-0000-0000-0000-000000000006'::uuid),
  ('a0000018-0000-0000-0000-000000000018'::uuid, 'c0000010-0000-0000-0000-000000000010'::uuid),
  ('a0000019-0000-0000-0000-000000000019'::uuid, 'c0000006-0000-0000-0000-000000000006'::uuid),
  ('a0000019-0000-0000-0000-000000000019'::uuid, 'c0000004-0000-0000-0000-000000000004'::uuid),
  ('a0000020-0000-0000-0000-000000000020'::uuid, 'c0000006-0000-0000-0000-000000000006'::uuid),
  ('a0000020-0000-0000-0000-000000000020'::uuid, 'c0000005-0000-0000-0000-000000000005'::uuid)
ON CONFLICT DO NOTHING;

-- ============================================
-- BOARD SUBSCRIPTIONS (Subscribe users to communities)
-- ============================================
CREATE TABLE IF NOT EXISTS board_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  board_id UUID REFERENCES boards(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, board_id)
);

INSERT INTO board_subscriptions (user_id, board_id)
VALUES 
  -- paras_parkash subscribes to awakening, meditation, consciousness
  ('11111111-1111-1111-1111-111111111111', 'b0000001-0000-0000-0000-000000000001'::uuid),
  ('11111111-1111-1111-1111-111111111111', 'b0000002-0000-0000-0000-000000000002'::uuid),
  ('11111111-1111-1111-1111-111111111111', 'b0000003-0000-0000-0000-000000000003'::uuid),
  -- cosmic_wanderer subscribes to cosmos, energy
  ('22222222-2222-2222-2222-222222222222', 'b0000006-0000-0000-0000-000000000006'::uuid),
  ('22222222-2222-2222-2222-222222222222', 'b0000004-0000-0000-0000-000000000004'::uuid),
  -- light_seeker subscribes to awakening, dreams
  ('33333333-3333-3333-3333-333333333333', 'b0000001-0000-0000-0000-000000000001'::uuid),
  ('33333333-3333-3333-3333-333333333333', 'b0000005-0000-0000-0000-000000000005'::uuid)
ON CONFLICT DO NOTHING;

-- ============================================
-- CONVERSATIONS (Direct Messages between users)
-- ============================================
INSERT INTO conversations (id, participant_1, participant_2, last_message, updated_at)
VALUES 
  -- Conversation between paras_parkash (a1b2c3d4) and cosmic_wanderer (e5f6g7h8)
  ('d0000001-0000-0000-0000-000000000001'::uuid, 'a1b2c3d4', 'e5f6g7h8', 'Hey, I loved your post about awakening!', NOW() - INTERVAL '2 hours'),
  -- Conversation between paras_parkash (a1b2c3d4) and light_seeker (i9j0k1l2)
  ('d0000002-0000-0000-0000-000000000002'::uuid, 'a1b2c3d4', 'i9j0k1l2', 'The energy shifts have been intense lately!', NOW() - INTERVAL '5 hours'),
  -- Conversation between light_seeker (i9j0k1l2) and dream_walker (u1v2w3x4)
  ('d0000003-0000-0000-0000-000000000003'::uuid, 'i9j0k1l2', 'u1v2w3x4', 'Want to discuss lucid dreaming techniques?', NOW() - INTERVAL '1 hour'),
  -- Conversation between cosmic_wanderer (e5f6g7h8) and star_child (c9d0e1f2)
  ('d0000004-0000-0000-0000-000000000004'::uuid, 'e5f6g7h8', 'c9d0e1f2', 'I think we might be from the same star system!', NOW() - INTERVAL '12 hours'),
  -- Conversation between energy_healer (q7r8s9t0) and soul_guide (y5z6a7b8)
  ('d0000005-0000-0000-0000-000000000005'::uuid, 'q7r8s9t0', 'y5z6a7b8', 'Thank you for the healing session recommendations.', NOW() - INTERVAL '1 day')
ON CONFLICT (id) DO NOTHING;

-- ============================================
-- MESSAGES (Actual message content in conversations)
-- ============================================
INSERT INTO messages (id, conversation_id, sender_hash, content, created_at)
VALUES 
  -- Messages in conversation 1 (paras_parkash <-> cosmic_wanderer)
  ('e0000001-0000-0000-0000-000000000001'::uuid, 'd0000001-0000-0000-0000-000000000001'::uuid, 'e5f6g7h8', 'Hi! I saw your post about spiritual awakening. It really resonated with me.', NOW() - INTERVAL '4 hours'),
  ('e0000002-0000-0000-0000-000000000002'::uuid, 'd0000001-0000-0000-0000-000000000001'::uuid, 'a1b2c3d4', 'Thanks for reaching out! Happy to share more about my journey.', NOW() - INTERVAL '3.5 hours'),
  ('e0000003-0000-0000-0000-000000000003'::uuid, 'd0000001-0000-0000-0000-000000000001'::uuid, 'e5f6g7h8', 'How long have you been on this path?', NOW() - INTERVAL '3 hours'),
  ('e0000004-0000-0000-0000-000000000004'::uuid, 'd0000001-0000-0000-0000-000000000001'::uuid, 'a1b2c3d4', 'About 3 years now. It started with intense synchronicities.', NOW() - INTERVAL '2.5 hours'),
  ('e0000005-0000-0000-0000-000000000005'::uuid, 'd0000001-0000-0000-0000-000000000001'::uuid, 'e5f6g7h8', 'Hey, I loved your post about awakening!', NOW() - INTERVAL '2 hours'),
  
  -- Messages in conversation 2 (paras_parkash <-> light_seeker)
  ('e0000006-0000-0000-0000-000000000006'::uuid, 'd0000002-0000-0000-0000-000000000002'::uuid, 'i9j0k1l2', 'Have you been feeling the energy shifts this week?', NOW() - INTERVAL '8 hours'),
  ('e0000007-0000-0000-0000-000000000007'::uuid, 'd0000002-0000-0000-0000-000000000002'::uuid, 'a1b2c3d4', 'Yes! Especially around 3am. The veil feels so thin.', NOW() - INTERVAL '7 hours'),
  ('e0000008-0000-0000-0000-000000000008'::uuid, 'd0000002-0000-0000-0000-000000000002'::uuid, 'i9j0k1l2', 'Same here! I have been receiving so many downloads.', NOW() - INTERVAL '6 hours'),
  ('e0000009-0000-0000-0000-000000000009'::uuid, 'd0000002-0000-0000-0000-000000000002'::uuid, 'a1b2c3d4', 'The energy shifts have been intense lately!', NOW() - INTERVAL '5 hours'),
  
  -- Messages in conversation 3 (light_seeker <-> dream_walker)
  ('e0000010-0000-0000-0000-000000000010'::uuid, 'd0000003-0000-0000-0000-000000000003'::uuid, 'u1v2w3x4', 'Hey! I noticed you are interested in lucid dreaming.', NOW() - INTERVAL '3 hours'),
  ('e0000011-0000-0000-0000-000000000011'::uuid, 'd0000003-0000-0000-0000-000000000003'::uuid, 'i9j0k1l2', 'Yes! I have been practicing for months now.', NOW() - INTERVAL '2.5 hours'),
  ('e0000012-0000-0000-0000-000000000012'::uuid, 'd0000003-0000-0000-0000-000000000003'::uuid, 'u1v2w3x4', 'Have you tried the WILD technique?', NOW() - INTERVAL '2 hours'),
  ('e0000013-0000-0000-0000-000000000013'::uuid, 'd0000003-0000-0000-0000-000000000003'::uuid, 'i9j0k1l2', 'Not yet, but I have heard great things about it.', NOW() - INTERVAL '1.5 hours'),
  ('e0000014-0000-0000-0000-000000000014'::uuid, 'd0000003-0000-0000-0000-000000000003'::uuid, 'u1v2w3x4', 'Want to discuss lucid dreaming techniques?', NOW() - INTERVAL '1 hour'),
  
  -- Messages in conversation 4 (cosmic_wanderer <-> star_child)
  ('e0000015-0000-0000-0000-000000000015'::uuid, 'd0000004-0000-0000-0000-000000000004'::uuid, 'c9d0e1f2', 'Your posts about Pleiadian origins really speak to me.', NOW() - INTERVAL '1 day'),
  ('e0000016-0000-0000-0000-000000000016'::uuid, 'd0000004-0000-0000-0000-000000000004'::uuid, 'e5f6g7h8', 'I feel a strong connection to the Pleiades too!', NOW() - INTERVAL '20 hours'),
  ('e0000017-0000-0000-0000-000000000017'::uuid, 'd0000004-0000-0000-0000-000000000004'::uuid, 'c9d0e1f2', 'Do you remember anything from before this incarnation?', NOW() - INTERVAL '16 hours'),
  ('e0000018-0000-0000-0000-000000000018'::uuid, 'd0000004-0000-0000-0000-000000000004'::uuid, 'e5f6g7h8', 'I think we might be from the same star system!', NOW() - INTERVAL '12 hours'),
  
  -- Messages in conversation 5 (energy_healer <-> soul_guide)
  ('e0000019-0000-0000-0000-000000000019'::uuid, 'd0000005-0000-0000-0000-000000000005'::uuid, 'y5z6a7b8', 'I saw you do energy healing. Can you recommend any techniques?', NOW() - INTERVAL '2 days'),
  ('e0000020-0000-0000-0000-000000000020'::uuid, 'd0000005-0000-0000-0000-000000000005'::uuid, 'q7r8s9t0', 'Of course! I recommend starting with grounding exercises.', NOW() - INTERVAL '1.5 days'),
  ('e0000021-0000-0000-0000-000000000021'::uuid, 'd0000005-0000-0000-0000-000000000005'::uuid, 'y5z6a7b8', 'That makes sense. What about chakra work?', NOW() - INTERVAL '1.2 days'),
  ('e0000022-0000-0000-0000-000000000022'::uuid, 'd0000005-0000-0000-0000-000000000005'::uuid, 'q7r8s9t0', 'Thank you for the healing session recommendations.', NOW() - INTERVAL '1 day')
ON CONFLICT (id) DO NOTHING;

-- ============================================
-- SAMPLE NOTIFICATIONS
-- ============================================
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK (type IN ('message', 'reply', 'mention', 'community_post')),
  title TEXT NOT NULL,
  content TEXT,
  reference_id UUID,
  reference_type TEXT,
  board_slug TEXT,
  is_read BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO notifications (id, user_id, type, title, content, reference_id, reference_type, board_slug, is_read, created_at)
VALUES 
  -- Notifications for paras_parkash
  ('f0000001-0000-0000-0000-000000000001'::uuid, '11111111-1111-1111-1111-111111111111', 'message', 'New message from cosmic_wanderer', 'Hey, I loved your post about awakening!', null, 'conversation', null, false, NOW() - INTERVAL '2 hours'),
  ('f0000002-0000-0000-0000-000000000002'::uuid, '11111111-1111-1111-1111-111111111111', 'reply', 'light_seeker replied to your post', 'This resonates so deeply with my own experience...', 'a0000001-0000-0000-0000-000000000001'::uuid, 'thread', null, false, NOW() - INTERVAL '5 hours'),
  ('f0000003-0000-0000-0000-000000000003'::uuid, '11111111-1111-1111-1111-111111111111', 'community_post', 'New post in /meditation/', 'Best Meditation Techniques for Beginners', 'a0000005-0000-0000-0000-000000000005'::uuid, 'thread', 'meditation', false, NOW() - INTERVAL '1 day'),
  ('f0000004-0000-0000-0000-000000000004'::uuid, '11111111-1111-1111-1111-111111111111', 'community_post', 'New post in /consciousness/', 'Exploring Different Dimensions of Reality', 'a0000010-0000-0000-0000-000000000010'::uuid, 'thread', 'consciousness', true, NOW() - INTERVAL '2 days'),
  
  -- Notifications for cosmic_wanderer
  ('f0000005-0000-0000-0000-000000000005'::uuid, '22222222-2222-2222-2222-222222222222', 'reply', 'energy_healer replied to your post', 'I had a similar experience during my awakening...', 'a0000012-0000-0000-0000-000000000012'::uuid, 'thread', null, false, NOW() - INTERVAL '3 hours'),
  ('f0000006-0000-0000-0000-000000000006'::uuid, '22222222-2222-2222-2222-222222222222', 'community_post', 'New post in /cosmos/', 'Messages from the Cosmos', 'a0000020-0000-0000-0000-000000000020'::uuid, 'thread', 'cosmos', false, NOW() - INTERVAL '12 hours'),
  
  -- Notifications for light_seeker
  ('f0000007-0000-0000-0000-000000000007'::uuid, '33333333-3333-3333-3333-333333333333', 'message', 'New message from dream_walker', 'Want to discuss lucid dreaming techniques?', null, 'conversation', null, false, NOW() - INTERVAL '1 hour'),
  ('f0000008-0000-0000-0000-000000000008'::uuid, '33333333-3333-3333-3333-333333333333', 'community_post', 'New post in /awakening/', 'How to Navigate Spiritual Awakening Symptoms', 'a0000004-0000-0000-0000-000000000004'::uuid, 'thread', 'awakening', false, NOW() - INTERVAL '6 hours')
ON CONFLICT (id) DO NOTHING;

-- ============================================
-- SUMMARY
-- ============================================
-- Created:
-- - 10 users (paras_parkash is moderator)
-- - 6 boards
-- - 20 threads (with pinned threads in each board)
-- - ~300 posts (15 per thread with nested replies)
-- - 10 trending tags
-- - Board subscriptions for 3 users
-- - 5 conversations with 22 messages (for Messages sidebar)
-- - 8 sample notifications

SELECT 'Seed data created successfully!' as status,
       (SELECT COUNT(*) FROM users WHERE id::text LIKE '%1111%' OR id::text LIKE '%2222%' OR id::text LIKE '%3333%' OR id::text LIKE '%4444%' OR id::text LIKE '%5555%' OR id::text LIKE '%6666%' OR id::text LIKE '%7777%' OR id::text LIKE '%8888%' OR id::text LIKE '%9999%' OR id::text LIKE '%aaaa%') as users_created,
       (SELECT COUNT(*) FROM threads WHERE id::text LIKE 'a0000%') as threads_created,
       (SELECT COUNT(*) FROM posts) as total_posts,
       (SELECT COUNT(*) FROM notifications) as notifications_created;
