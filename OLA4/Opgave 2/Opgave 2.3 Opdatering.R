# Opgave 2.3 - opdater databasen ud fra kørsel II (13/11)
library(DBI)
library(RMariaDB)
library(dplyr)

# Arbejdsmappe
setwd("~/Desktop/rds filer")

# Adgangskode
if (!nzchar(Sys.getenv("localpw"))) {
  Sys.setenv(localpw = rstudioapi::askForPassword("MySQL adgangskode"))
}

# Forbindelse til databasen
con <- dbConnect(MariaDB(),
                 host = "localhost",
                 user = "root",
                 password = Sys.getenv("localpw"),
                 dbname = "bilbasen",
                 port = 3306)

# 1. funktion: sammenlign forrige kørsel i databasen med en ny kørsel
sammenlign_koersler <- function(con, ny) {
  # forrige kørsel: seneste pris for alle biler, der ikke er solgt
  forrige <- dbGetQuery(con, "
    SELECT b.carid, s.price
    FROM bil b
    JOIN seneste_pris s ON b.carid = s.carid
    WHERE b.sold = FALSE;")
  
  list(
    # a) nye: findes i den nye kørsel, men ikke i databasen
    nye      = ny |> filter(!carid %in% forrige$carid),
    # b) ændrede: findes begge steder, men prisen er forskellig
    aendrede = ny |> inner_join(forrige, by = "carid", suffix = c("", "_forrige")) |>
      filter(price != price_forrige),
    # c) solgte: findes i databasen, men mangler i den nye kørsel
    solgte   = forrige |> filter(!carid %in% ny$carid)
  )
}

# 2. funktion: opdater databasen ud fra sammenligningen
opdater_db <- function(con, res) {
  dbWithTransaction(con, {     # alt eller intet: fejler ét trin, rulles alt tilbage
    
    # a) nye biler: først i bil (faste data), derefter i pris
    if (nrow(res$nye) > 0) {
      nye_bil <- res$nye |> select(-price, -scrapedate) |> mutate(sold = FALSE)
      dbWriteTable(con, "bil", nye_bil, append = TRUE)
      dbWriteTable(con, "pris", res$nye |> select(carid, scrapedate, price), append = TRUE)
    }
    
    # b) ændrede priser: en NY række i pris – den gamle pris bliver liggende
    if (nrow(res$aendrede) > 0) {
      dbWriteTable(con, "pris", res$aendrede |> select(carid, scrapedate, price), append = TRUE)
    }
    
    # c) solgte biler: slettes ikke, men markeres med sold = TRUE
    if (nrow(res$solgte) > 0) {
      dbExecute(con, paste0("UPDATE bil SET sold = TRUE WHERE carid IN (",
                            paste(res$solgte$carid, collapse = ", "), ");"))
    }
  })
}

# 3. kør på kørsel II
koersel2 <- readRDS("koersel2.rds")
koersel2$carid     <- as.integer(koersel2$carid)
koersel2$dealer_id <- as.integer(koersel2$dealer_id)

res <- sammenlign_koersler(con, koersel2)

# Kontrol før opdatering
sapply(res, nrow)

# Stop automatisk, hvis tallene ikke passer
stopifnot(
  nrow(res$nye) == 2,
  nrow(res$aendrede) == 3,
  nrow(res$solgte) == 5
)

# Opdater databasen
opdater_db(con, res)

# 4. kontrol efter opdateringen
dbGetQuery(con, "SELECT COUNT(*) AS biler FROM bil;")                    # 1509
dbGetQuery(con, "SELECT COUNT(*) AS solgte FROM bil WHERE sold = TRUE;") # 5
dbGetQuery(con, "SELECT COUNT(*) AS priser FROM pris;")                  # 1512

# prishistorik for de tre biler med ny pris
dbGetQuery(con, paste0("SELECT carid, scrapedate, price FROM pris WHERE carid IN (",
                       paste(res$aendrede$carid, collapse = ", "),
                       ") ORDER BY carid, scrapedate;"))

dbDisconnect(con)