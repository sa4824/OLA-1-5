# Opgave 2.2  gem første kørsel (12/11) i databasen bilbasen
library(DBI)
library(RMariaDB)

# Arbejd på skrivebordet
setwd("~/Desktop/rds filer")

# forbindelse  adgangskoden ligger i .Renviron, ikke i koden
con <- dbConnect(MariaDB(),
                 host = "localhost",
                 user = "root",
                 password = Sys.getenv("localpw"),
                 dbname = "bilbasen",
                 port = 3306)

#hvis den driller
Sys.setenv(localpw = rstudioapi::askForPassword("MySQL adgangskode"))

# indlæs data fra opgave 1.1
forhandler <- readRDS("forhandler.rds")
bil        <- readRDS("bil.rds")
pris       <- readRDS("pris.rds")

# id'er er gemt som tekst i R  lav dem om til heltal som i skemaet
forhandler$dealer_id <- as.integer(forhandler$dealer_id)
bil$carid            <- as.integer(bil$carid)
bil$dealer_id        <- as.integer(bil$dealer_id)
pris$carid           <- as.integer(pris$carid)

# skriv i den rigtige rækkefølge pga. fremmednøglerne:
# forhandler -> bil -> pris
# append = TRUE: tabellerne findes allerede, så vi tilføjer kun rækker
dbWriteTable(con, "forhandler", forhandler, append = TRUE)
dbWriteTable(con, "bil",        bil,        append = TRUE)
dbWriteTable(con, "pris",       pris,       append = TRUE)

# tjek: passer antallet af rækker?
dbGetQuery(con, "SELECT COUNT(*) AS forhandlere FROM forhandler;")   # 381
dbGetQuery(con, "SELECT COUNT(*) AS biler FROM bil;")                # 1507
dbGetQuery(con, "SELECT COUNT(*) AS priser FROM pris;")              # 1507

dbDisconnect(con)
