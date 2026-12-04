#OLA 4
#Opgave 1.1 - Rens data med regulære udtryk
#input:  id4_biler_2026-11-13.rds
#output: id4_biler_ren6.rds

library(dplyr)
library(stringr)

#de første 14 kolonner (links ... scrapedate) er de samme som i den gamle id4_biler.rds
cars = readRDS("id4_biler_2026-11-13.rds") %>% select(links:scrapedate)

#1. KIG PÅ DEN LÆNGSTE BESKRIVELSE

cars = cars %>%
  mutate(chars = nchar(description)) %>%
  arrange(desc(chars))

writeLines(cars$description[1], "car.txt")
charToRaw(substr(cars$description[1], 1, 20))   # linjeskift = 0a

#2. RENS TEKSTEN
# \\p{So}    : alle emojis og symboler (✅ 🔋 📞)
# str_squish : linjeskift og dobbelte mellemrum -> ét mellemrum
# NB: 63 annoncer skriver med "fede" unicode-bogstaver (𝙂𝘼𝙍𝘼𝙉𝙏𝙄). De ligner
#     bogstaver, men er andre tegn, så regex finder dem ikke. Det rammer kun
#     få biler (fx 9 x finansiering, 3 x garanti), så vi lader dem være.

cars = cars %>%
  mutate(
    desc_ren    = str_squish(str_remove_all(description, "\\p{So}")),
    desc_lower  = str_to_lower(desc_ren)
  )

#3. TÆL TING I TEKSTEN

cars = cars %>%
  mutate(
    antal_emojis = str_count(description, "\\p{So}"),
    antal_caps   = str_count(description, "\\p{Lu}{4,}"),   # ord med 4+ STORE bogstaver
    antal_ord    = str_count(desc_ren, "\\w+")
  )

#4. FIND KONTAKTINFO

cars = cars %>%
  mutate(
    tlf           = str_trim(str_extract(desc_ren, "(\\+45 ?)?\\b[2-9](\\d ?){7}")),  # 8 cifre, starter med 2-9
    email         = str_extract(desc_ren, "[\\w.]+@[\\w.]+\\.\\w+"),                   # navn@firma.dk
    web           = str_extract(desc_lower, "www\\.[\\w-]+\\.dk"),                     # www.firma.dk
    adresse_tekst = str_extract(desc_ren, "\\w+ \\d+\\w?, \\d{4} \\w+")                # Vej 12, 1234 By
  )

#5. FIND UDSTYR OG STAND (TRUE/FALSE)

cars = cars %>%
  mutate(
    solgt        = str_detect(desc_lower, "^solgt"),
    varmepumpe   = str_detect(desc_lower, "varmepumpe"),
    traek        = str_detect(desc_lower, "anhængertræk|svingbart træk|aftageligt træk|trækkrog|el-træk|elektrisk træk"),
    servicebog   = str_detect(desc_lower, "service ok|servicebog|fuld service"),
    nysynet      = str_detect(desc_lower, "ny ?synet"),
    en_ejer      = str_detect(desc_lower, "(1|én|en) ejer"),
    garanti      = str_detect(desc_lower, "garanti"),
    panorama     = str_detect(desc_lower, "panorama"),
    headup       = str_detect(desc_lower, "head-?up"),
    ikke_ryger   = str_detect(desc_lower, "ikke ?ryger"),
    finansiering = str_detect(desc_lower, "finansiering|lån")
  )

#6. RENS VARIANT OG LOKATION
# variant:  "77 Pro Performance 5d"  ->  batteri 77, udstyr Pro
# location: "Odense NV, Fyn"         ->  by "Odense NV", landsdel "Fyn"

cars = cars %>%
  mutate(
    batteri_variant = as.numeric(str_extract(variant, "^\\d+")),
    udstyr          = str_extract(variant, "(?i)pure|pro|style|gtx|max|life|business|move|1st|tech|top sport|family"),
    firehjul        = str_detect(variant, "4Motion"),
    ny_bil          = km <= 100,
    by              = str_remove(location, ",.*"),
    landsdel        = str_remove(location, ".*, ")
  )

#7. TJEK RESULTATET

cars %>% select(solgt, varmepumpe:finansiering) %>% colSums(na.rm = TRUE)
table(cars$udstyr)
table(cars$landsdel)

#8. HYPPIGSTE ORD (KPI)

stopord = c("bilen", "eller", "foran", "begge", "automatisk", "elektrisk",
            "assist", "kontakt", "denne", "inden")

ord = str_to_lower(unlist(str_extract_all(cars$desc_ren, "\\w{5,}")))   # ord med 5+ bogstaver
ord = ord[!ord %in% stopord]
head(sort(table(ord), decreasing = TRUE), 10)

#9. FJERN SOLGTE OG NYE BILER OG GEM

cars_ren = cars %>% filter(solgt == FALSE | is.na(solgt), ny_bil == FALSE)
nrow(cars_ren)   # 1467

cars_ren %>% group_by(udstyr) %>% summarise(antal = n(), gns_pris = mean(price))

saveRDS(cars_ren, "id4_biler_ren6.rds")
