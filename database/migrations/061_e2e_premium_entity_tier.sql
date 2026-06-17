-- 061_e2e_premium_entity_tier.sql
-- The app stores subscription tier in TWO places: the `subscriptions` table
-- (checked by requirePremium middleware on /api/pro-* routes — set in 060) AND a
-- denormalized `subscription_tier` column on each entity table (doctors/hospitals/
-- labs/pharmacies), which is what /doctors/me, the dashboard PRO-tab reveal
-- (pro-*.js checkProAccess), and lab/pharmacy premium gates actually read.
-- Set the entity column to 'premium' for the e2e provider accounts too, so PRO
-- UI renders. Scoped to *.medime-test.com e2e accounts. Idempotent.

UPDATE doctors    SET subscription_tier = 'premium'
  WHERE user_id = (SELECT id FROM users WHERE email = 'dr.ethan.brooks@medime-test.com');
UPDATE hospitals  SET subscription_tier = 'premium'
  WHERE user_id = (SELECT id FROM users WHERE email = 'greenvalley.hospital@medime-test.com');
UPDATE labs       SET subscription_tier = 'premium'
  WHERE user_id = (SELECT id FROM users WHERE email = 'quicktest.lab@medime-test.com');
UPDATE pharmacies SET subscription_tier = 'premium'
  WHERE user_id = (SELECT id FROM users WHERE email = 'medcare.pharmacy@medime-test.com');
