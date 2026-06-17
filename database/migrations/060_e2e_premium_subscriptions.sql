-- 060_e2e_premium_subscriptions.sql
-- Grant 'premium' tier to the e2e provider test accounts so PRO-feature E2E tests
-- (pro-doctor/hospital/lab/pharmacy, billing) can exercise premium-gated endpoints.
-- Scoped strictly to *.medime-test.com e2e accounts; real users are untouched.
-- Idempotent: re-runnable.

DO $$
DECLARE
  e2e_emails TEXT[] := ARRAY[
    'dr.ethan.brooks@medime-test.com',
    'greenvalley.hospital@medime-test.com',
    'quicktest.lab@medime-test.com',
    'medcare.pharmacy@medime-test.com'
  ];
  em TEXT;
  uid UUID;
BEGIN
  FOREACH em IN ARRAY e2e_emails LOOP
    SELECT id INTO uid FROM users WHERE email = em;
    IF uid IS NULL THEN
      RAISE NOTICE 'e2e account % not found — skipping', em;
      CONTINUE;
    END IF;
    IF EXISTS (SELECT 1 FROM subscriptions WHERE user_id = uid) THEN
      UPDATE subscriptions
        SET tier = 'premium', is_active = true, features = '{"all": true}'
        WHERE user_id = uid;
    ELSE
      INSERT INTO subscriptions (user_id, tier, is_active, features)
        VALUES (uid, 'premium', true, '{"all": true}');
    END IF;
    RAISE NOTICE 'premium granted to % (%)', em, uid;
  END LOOP;
END $$;
