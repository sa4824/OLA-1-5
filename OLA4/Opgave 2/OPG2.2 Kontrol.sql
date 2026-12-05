USE bilbasen;

-- 1. hvor mange rækker er der i hver tabel?
SELECT COUNT(*) FROM forhandler;   -- 381
SELECT COUNT(*) FROM bil;          -- 1507
SELECT COUNT(*) FROM pris;         -- 1507

-- 2. kig på de første rækker, ligesom head() i R
SELECT * FROM bil LIMIT 5;

-- 3. hvor mange biler er solgt? (endnu ingen)
SELECT COUNT(*) FROM bil WHERE sold = TRUE;   -- 0

-- 4. bil + forhandler + seneste pris samlet (join)
SELECT b.carid, b.variant, f.dealer_name, s.price
FROM bil b
LEFT JOIN forhandler f ON b.dealer_id = f.dealer_id
LEFT JOIN seneste_pris s ON b.carid = s.carid
LIMIT 10;