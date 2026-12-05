USE bilbasen;

-- 1. antal rækker efter kørsel II
SELECT COUNT(*) FROM forhandler;              -- 381 (uændret)
SELECT COUNT(*) FROM bil;                     -- 1509 (2 nye biler)
SELECT COUNT(*) FROM pris;                    -- 1512 (2 nye + 3 ændrede priser)
SELECT COUNT(*) FROM bil WHERE sold = TRUE;   -- 5 solgte biler

-- 2. de 5 solgte biler – de er ikke slettet, kun markeret
SELECT carid, variant, sold
FROM bil
WHERE sold = TRUE;

-- 3. biler med mere end én pris = prishistorik
SELECT carid, COUNT(*) AS antal_priser
FROM pris
GROUP BY carid
HAVING COUNT(*) > 1;                          -- 3 biler med 2 priser hver

-- 4. de 2 nye biler fra 13/11
SELECT b.carid, b.variant, p.scrapedate, p.price
FROM bil b
JOIN pris p ON b.carid = p.carid
WHERE p.scrapedate = '2026-11-13'
  AND b.carid NOT IN (SELECT carid FROM pris WHERE scrapedate = '2026-11-12');
  
-- 5. prishistorik for de 3 biler med ny pris
SELECT carid, scrapedate, price
FROM pris
WHERE carid IN (6992870, 7040898, 7052711)
ORDER BY carid, scrapedate;  