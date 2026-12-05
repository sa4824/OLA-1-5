
-- OLA 4  Opgave 2.1: Skema for Bilbasen-data (VW ID.4, el)
-- Invariante entiteter: forhandler og bil
-- Varierende data (tidsserie): pris
-- utf8mb4, fordi beskrivelserne indeholder emojis og specielle tegn

CREATE DATABASE IF NOT EXISTS bilbasen
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_danish_ci;

USE bilbasen;

-- forhandler: én række pr. forhandler (ændrer sig ikke mellem kørsler)

CREATE TABLE IF NOT EXISTS forhandler (
  dealer_id      INT          NOT NULL,   -- Bilbasens forhandler-id
  dealer_name    VARCHAR(150) NOT NULL,   -- længste navn i data: 72 tegn
  dealer_adr     VARCHAR(100),
  dealer_postnr  CHAR(4),
  cvr            CHAR(8),                 -- CVR har altid 8 cifre
  kaede          VARCHAR(50),             -- NULL = ikke del af en kæde
  antal_annoncer INT,
  hjemmeside     VARCHAR(300),            -- længste link i data: 186 tegn
  PRIMARY KEY (dealer_id)
);



-- bil: bilens faste oplysninger (ændrer sig ikke mellem kørsler)

CREATE TABLE IF NOT EXISTS bil (
  carid        INT          NOT NULL,     -- Bilbasens bil-id fra HTML-koden
  dealer_id    INT          NULL,         -- NULL = privat sælger (22 biler)
  link         VARCHAR(200) NOT NULL,
  make_model   VARCHAR(100),
  variant      VARCHAR(100),
  aar          SMALLINT,
  modelaar     SMALLINT,
  foerste_reg  VARCHAR(10),               -- fx "8/2023"
  km           INT,
  raekkevidde  SMALLINT,
  batteri_kwh  DECIMAL(4,1),              -- fx 77.0
  forbrug_whkm SMALLINT,
  afgift_aar   INT,
  hk           SMALLINT,
  acceleration DECIMAL(3,1),              -- fx 8.5
  tophastighed SMALLINT,
  traekvaegt   INT,
  farve        VARCHAR(50),
  location     VARCHAR(100),
  description  TEXT,                      -- længste beskrivelse: ca. 8.000 tegn
  sold         BOOLEAN      NOT NULL DEFAULT FALSE,   -- solgte biler slettes ikke
  PRIMARY KEY (carid),
  FOREIGN KEY (dealer_id) REFERENCES forhandler(dealer_id)
);

-- pris: varierende data som tidsserie
-- ny række ved ny bil eller ny pris – den gamle pris overskrives ikke

CREATE TABLE IF NOT EXISTS pris (
  carid      INT  NOT NULL,
  scrapedate DATE NOT NULL,
  price      INT  NOT NULL,
  PRIMARY KEY (carid, scrapedate),        -- højst én pris pr. bil pr. dag
  FOREIGN KEY (carid) REFERENCES bil(carid)
);



-- seneste_pris: linker hver bil til den sidst forekommende observation

CREATE OR REPLACE VIEW seneste_pris AS
SELECT p.carid, p.scrapedate, p.price
FROM pris p
JOIN (SELECT carid, MAX(scrapedate) AS seneste
      FROM pris
      GROUP BY carid) s
  ON p.carid = s.carid
 AND p.scrapedate = s.seneste;