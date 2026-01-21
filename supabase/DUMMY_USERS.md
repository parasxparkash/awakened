# Dummy Users for Testing

## User Credentials

| # | Username | Email | Password | Role |
|---|----------|-------|----------|------|
| 1 | paras_parkash | paras@example.com | bilal666verma | Moderator |
| 2 | cosmic_wanderer | cosmic@example.com | starlight123 | User |
| 3 | light_seeker | light@example.com | awakening456 | User |
| 4 | astral_traveler | astral@example.com | cosmos789 | User |
| 5 | energy_healer | energy@example.com | healing321 | User |
| 6 | dream_walker | dream@example.com | dreams654 | User |
| 7 | soul_guide | soul@example.com | spirit987 | User |
| 8 | star_child | star@example.com | universe111 | User |
| 9 | moon_dancer | moon@example.com | lunar222 | User |
| 10 | sun_warrior | sun@example.com | solar333 | User |

## Important Notes

1. **For Supabase Auth**: The SQL seed file creates entries in the `public.users` table only. For actual login functionality, you need to create these users in Supabase Auth:

   - Go to Supabase Dashboard > Authentication > Users
   - Click "Add User" > "Create New User"
   - Enter the email and password from the table above
   - The trigger/app will link them to the existing user profile

2. **Alternatively**, use the Supabase SQL Editor to create auth users (requires service role):
   ```sql
   -- This requires running in Supabase Dashboard with service role
   -- Or using the Admin API
   ```

3. **Test Data Created**:
   - 10 users (1 moderator: paras_parkash)
   - 6 boards (awakening, meditation, consciousness, energy, dreams, cosmos)
   - 20 threads across all boards
   - ~300 posts (15 per thread with nested replies)
   - 10 trending tags

## How to Run the Seed Script

1. Open Supabase Dashboard
2. Go to SQL Editor
3. Copy the contents of `seed_dummy_data.sql`
4. Run the script

Or using Supabase CLI:
```bash
supabase db reset --db-url YOUR_DB_URL
supabase db push
psql YOUR_DB_URL -f supabase/seed_dummy_data.sql
```
