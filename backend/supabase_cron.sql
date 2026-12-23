CREATE OR REPLACE FUNCTION reset_credits()
RETURNS void
LANGUAGE sql
AS $$
    UPDATE users
    SET request_limits = 10;
$$;

SELECT cron.schedule(
    'reset-credits-daily',
    '0 0 * * *',
    $$SELECT reset_credits();$$
);
