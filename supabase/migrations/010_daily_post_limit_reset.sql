-- Create function to reset daily post counts
-- This should be run daily at midnight to reset all users' post_count to 0

CREATE OR REPLACE FUNCTION reset_daily_post_counts()
RETURNS void AS $$
BEGIN
  UPDATE users SET post_count = 0;
END;
$$ LANGUAGE plpgsql;

-- IMPORTANT: Before running the scheduling part below, you MUST enable pg_cron extension:
-- 1. Go to Supabase Dashboard → Database → Extensions
-- 2. Search for "pg_cron" 
-- 3. Click "Enable" button
-- 4. Then run the scheduling part below

-- Schedule the reset function to run daily at midnight UTC
-- This will only work if pg_cron extension is enabled
DO $$
DECLARE
  job_id bigint;
BEGIN
  -- Check if pg_cron extension exists
  IF EXISTS (
    SELECT 1 FROM pg_extension WHERE extname = 'pg_cron'
  ) THEN
    -- Check if job already exists
    IF NOT EXISTS (
      SELECT 1 FROM cron.job WHERE jobname = 'reset-daily-post-counts'
    ) THEN
      -- Schedule daily reset at midnight UTC (00:00)
      SELECT cron.schedule(
        'reset-daily-post-counts',
        '0 0 * * *',
        'SELECT reset_daily_post_counts()'
      ) INTO job_id;
      RAISE NOTICE 'Scheduled job "reset-daily-post-counts" successfully created with ID: %', job_id;
    ELSE
      RAISE NOTICE 'Job "reset-daily-post-counts" already exists';
    END IF;
  ELSE
    RAISE WARNING 'pg_cron extension is not enabled. Please enable it in Supabase Dashboard → Database → Extensions, then run: SELECT cron.schedule(''reset-daily-post-counts'', ''0 0 * * *'', ''SELECT reset_daily_post_counts()'');';
  END IF;
END $$;

-- To manually unschedule the job (if needed):
-- SELECT cron.unschedule('reset-daily-post-counts');

-- To verify the job is scheduled:
-- SELECT * FROM cron.job WHERE jobname = 'reset-daily-post-counts';
