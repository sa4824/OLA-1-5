#OLA 4

#Opgave 1.1 - Hente data fra Bilbasen

#lukket serie: VW ID.4, el, uden leasing (ca. 1507 biler = 51 sider)

#pakker
library(chromote)
library(rvest)
library(dplyr)
library(logr)
library(stringr)

#init log
log_open(file_name = "carlog")

#init chromote
options(chromote.headless = FALSE)
b <- ChromoteSession$new()

#find startlink
#bilbasen.dk -> VW -> ID.4 -> El -> side 2 -> kopier url -> slet tallet efter page=

baseurl="https://www.bilbasen.dk/brugt/bil/vw/id2314?fuel=3&includeengroscvr=true&includeleasing=false&page="
limit=55   

#åbn side 1 og vis browseren 

b$Page$navigate(paste0(baseurl, 1))
Sys.sleep(4)
b$view()

#devTools i vinduet: Command + I -> klik på pris, model osv

#DEL 1: HENT ALLE SIDER

#tom tabel med kolonnenavne

carname=c("links","make_model","prices","details","description","location")
cardf=as.data.frame(matrix(data="",nrow = 0,ncol = 6))
colnames(cardf)=carname

for (i in (1:limit)) {
  
  #build url
  url=paste0(baseurl,i)
  b$Page$navigate(url)
  Sys.sleep(sample(3:7,1,replace = F))
  
  #chrome to site
  html <- b$Runtime$evaluate("document.documentElement.outerHTML")$result$value
  Sys.sleep(1)
  
  #rvest the static content
  page <- read_html(html)
  log_print(url)
  
  #find alle biler på siden - én article = én bil
  carlist=page %>% html_elements("article[data-e2e='search-result-card']")
  
  #ingen biler = sidste side er nået
  if (length(carlist) == 0) break
  
  tryCatch({
    #tag hver ting ud af hver bil
    links       <- carlist %>% html_element("a[data-e2e='search-result-link']") %>% html_attr("href")
    make_model  <- carlist %>% html_element("[data-e2e='search-result-make-model']") %>% html_text2()
    prices      <- carlist %>% html_element("[data-e2e='search-result-price']") %>% html_text2()
    details     <- carlist %>% html_element("[class*='Listing_details']") %>% html_text2()
    description <- carlist %>% html_element("[class*='Listing_description']") %>% html_text2()
    location    <- carlist %>% html_element("[class*='Listing_location']") %>% html_text2()
    
    tmpdf = data.frame(
      links=links,
      make_model=make_model,
      prices=prices,
      details=details,
      description=description,
      location=location
    )
    
    cardf=rbind(cardf, tmpdf)
    print(str_c("Side ", i, " - ", nrow(cardf), " biler"))
  }, error = function(e){
    log_print(str_c("Error at iteration", i, ":", conditionMessage(e)))
    return(i)
  }
  )
}

#gem råt data med det samme
saveRDS(cardf, "id4_raa.rds")

#DEL 2: BILENS ID

#id'et står i html-koden sidst i linket
cardf$carid = str_extract(cardf$links, "\\d+$")

#fjern dubletter (listen kan flytte sig mens vi scraper)
cardf = cardf %>% distinct(carid, .keep_all = TRUE)

#DEL 3: RENS DATA

#pris: "329.800 kr." -> 329800
cardf$price = as.numeric(str_remove_all(cardf$prices, "[^0-9]"))

#details: "10/2025\n12.000 km\n570 km rækkevidde\nEl"
cardf$aar = as.numeric(str_extract(cardf$details, "\\d{4}"))

cardf$km = str_extract(cardf$details, "[0-9.]+ km\n")
cardf$km = as.numeric(str_remove_all(cardf$km, "[^0-9]"))

cardf$raekkevidde = str_extract(cardf$details, "\\d+ km rækkevidde")
cardf$raekkevidde = as.numeric(str_extract(cardf$raekkevidde, "\\d+"))

#variant: "VW ID.4\n77 Pro 5d" -> "77 Pro 5d"
cardf$variant = str_remove(cardf$make_model, "VW ID.4\n")

#solgt men stadig på listen?
cardf$solgt = str_detect(cardf$description, "^SOLGT")

#dato for scraping (bruges i opgave 2)
cardf$scrapedate = Sys.Date()

nrow(cardf)
View(cardf)
saveRDS(cardf, "id4_biler.rds")

#DEL 4: TEST FORHANDLER PÅ ÉN BIL 

b$Page$navigate(cardf$links[1])
Sys.sleep(5)
b$view()

html <- b$Runtime$evaluate("document.documentElement.outerHTML")$result$value
bilside <- read_html(html)

#boksen med forhandleren

sellerbox <- bilside %>% html_element("[data-e2e='vip-section-dealer-info']")
sellerbox %>% html_text2()

#forhandlerens navn

sellerbox %>% html_element("h2") %>% html_text2()

#link til forhandleren
dealer_link <- sellerbox %>% html_element("a[data-e2e='sellers-other-ads-cta']") %>% html_attr("href")
dealer_link
str_extract(dealer_link, "\\d+$")   # forhandlerens id = 22225

#adresse
sellerbox %>% html_element("a[data-e2e='seller-address']") %>% html_text2()

#CVR
cvrtekst <- sellerbox %>% html_element("[class*='SellerInfoComponent-cvr']") %>% html_text2()
cvrtekst
str_extract(cvrtekst, "\\d{8}")

#antal annoncer
sellerbox %>% html_element("a[data-e2e='sellers-other-ads-cta']") %>% html_text2()

#Detaljer-tabellen. vi tager kun teksten fra Detaljer-sektionen og søger efter overskriften og tallet efter den
sidetekst <- bilside %>% html_element("[aria-label='Detaljer']") %>% html_text2()
sidetekst
str_match(sidetekst, "Batterikapacitet\\s*([0-9,]+)")[,2]     # fx "77,0"
str_match(sidetekst, "Energiforbrug\\s*(\\d+)")[,2]            # fx "173"
str_match(sidetekst, "Rækkevidde\\s*\\(WLTP\\)\\s*(\\d+)")[,2] # fx "518"
str_match(sidetekst, "1\\. registrering\\s*(\\d+/\\d{4})")[,2] # fx "8/2023"


#DEL 5: FORHANDLER FRA ALLE BILER
#tager ca. 5 sek. pr. bil -> 1500 biler = ca. 2 timer.
#den gemmer for hver 100 biler, så man ikke mister noget hvis den stopper

dealerdf = data.frame()

for (j in 1:nrow(cardf)) {
  link = cardf$links[j]
  b$Page$navigate(link)
  Sys.sleep(sample(3:6,1,replace = F))
  log_print(str_c(j, " af ", nrow(cardf), ": ", link))
  
  tryCatch({
    html <- b$Runtime$evaluate("document.documentElement.outerHTML")$result$value
    bilside <- read_html(html)
    
    sellerbox   <- bilside %>% html_element("[data-e2e='vip-section-dealer-info']")
    dealer_name <- sellerbox %>% html_element("h2") %>% html_text2()
    dealer_link <- sellerbox %>% html_element("a[data-e2e='sellers-other-ads-cta']") %>% html_attr("href")
    dealer_adr  <- sellerbox %>% html_element("a[data-e2e='seller-address']") %>% html_text2()
    cvrtekst    <- sellerbox %>% html_element("[class*='SellerInfoComponent-cvr']") %>% html_text2()
    annoncetekst <- sellerbox %>% html_element("a[data-e2e='sellers-other-ads-cta']") %>% html_text2()   # "Se forhandlerens 11 annoncer"
    hjemmeside  <- sellerbox %>% html_element("a[href*='utm_source=bilbasen']") %>% html_attr("href")
    
    #Detaljer-tabellen: <div ... aria-label="Detaljer"> - vi søger kun i den sektion
    sidetekst   <- bilside %>% html_element("[aria-label='Detaljer']") %>% html_text2()
    
    tmp = data.frame(
      carid          = cardf$carid[j],
      # forhandler
      dealer_id      = str_extract(dealer_link, "\\d+$"),
      dealer_name    = dealer_name,
      dealer_adr     = dealer_adr,
      dealer_postnr  = str_extract(dealer_adr, "\\d{4}"),
      cvr            = str_extract(cvrtekst, "\\d{8}"),
      antal_annoncer = as.numeric(str_extract(annoncetekst, "\\d+")),
      kaede          = str_extract(dealer_name, "(?<=en del af ).+"),
      hjemmeside     = hjemmeside,
      dealer_link    = dealer_link,
      # bilens detaljer
      modelaar       = str_match(sidetekst, "Modelår\\s*(\\d{4})")[,2],
      foerste_reg    = str_match(sidetekst, "1\\. registrering\\s*(\\d+/\\d{4})")[,2],
      wltp_km        = str_match(sidetekst, "Rækkevidde\\s*\\(WLTP\\)\\s*(\\d+)")[,2],
      batteri_kwh    = str_match(sidetekst, "Batterikapacitet\\s*([0-9,]+)")[,2],
      forbrug_whkm   = str_match(sidetekst, "Energiforbrug\\s*(\\d+)")[,2],
      # fra den skjulte tabel (car-facts-table-collapsed)
      afgift_aar     = str_match(sidetekst, "Periodisk afgift\\s*([0-9.]+)")[,2],
      hk             = str_match(sidetekst, "Ydelse\\s*(\\d+) hk")[,2],
      acceleration   = str_match(sidetekst, "Acceleration\\s*([0-9,]+)")[,2],
      tophastighed   = str_match(sidetekst, "Tophastighed\\s*(\\d+)")[,2],
      traekvaegt     = str_match(sidetekst, "Trækvægt\\s*([0-9.]+)")[,2],
      farve          = str_match(sidetekst, "Farve\\s*([^\\n]+)")[,2]
    )
    
    dealerdf = rbind(dealerdf, tmp)
  }, error = function(e){
    log_print(str_c("Error at car ", j, ": ", conditionMessage(e)))
  })
  
  #gem for hver 100 biler
  if (j %% 100 == 0) {
    saveRDS(dealerdf, "id4_dealer_tmp.rds")
    print(str_c(j, " biler færdige"))
  }
}

saveRDS(dealerdf, "id4_dealer_alle.rds")

#bilens detaljer: tekst -> tal ("77,0" -> 77.0)

dealerdf$modelaar     = as.numeric(dealerdf$modelaar)
dealerdf$wltp_km      = as.numeric(dealerdf$wltp_km)
dealerdf$batteri_kwh  = as.numeric(str_replace(dealerdf$batteri_kwh, ",", "."))
dealerdf$forbrug_whkm = as.numeric(dealerdf$forbrug_whkm)
dealerdf$afgift_aar   = as.numeric(str_remove_all(dealerdf$afgift_aar, "\\."))      # "1.020" -> 1020
dealerdf$hk           = as.numeric(dealerdf$hk)
dealerdf$acceleration = as.numeric(str_replace(dealerdf$acceleration, ",", "."))   # "8,5" -> 8.5
dealerdf$tophastighed = as.numeric(dealerdf$tophastighed)
dealerdf$traekvaegt   = as.numeric(str_remove_all(dealerdf$traekvaegt, "\\."))     # "1.000" -> 1000

#sæt forhandler-id og bilens detaljer på bilerne (via carid)

cardf = left_join(cardf,
                  dealerdf %>% select(carid, dealer_id, modelaar, foerste_reg, wltp_km,
                                      batteri_kwh, forbrug_whkm,
                                      afgift_aar, hk, acceleration, tophastighed, traekvaegt, farve),
                  by = "carid")


#DEL 6: FORHANDLERTABEL

#én række pr. forhandler (mange biler har samme forhandler)

forhandlere = dealerdf %>%
  select(dealer_id, dealer_name, dealer_adr, dealer_postnr, cvr, antal_annoncer, kaede, hjemmeside) %>%
  distinct(dealer_id, .keep_all = TRUE)

nrow(forhandlere)             # antal forskellige forhandlere

#DEL 7: TJEK DATA

nrow(cardf)                     # sammenlign med antallet på bilbasen (ca. 1507)
sum(is.na(cardf$price))         # biler uden pris
sum(is.na(cardf$km))            # biler uden km
sum(is.na(cardf$dealer_id))     # biler uden forhandler (private sælgere?)
sum(cardf$solgt, na.rm = TRUE)  # biler der er solgt men stadig vises
summary(cardf$price)
summary(cardf$km)
table(cardf$aar)

#DEL 8: EKSTRA VARIABLE TIL ANALYSE

#bilens alder og km pr. år (en bil der kører meget slides mere)
cardf$alder     = as.numeric(format(Sys.Date(), "%Y")) - cardf$aar
cardf$km_pr_aar = cardf$km / pmax(cardf$alder, 1)      # pmax: undgå at dele med 0

#region ud fra forhandlerens postnummer (første ciffer)
cardf = left_join(cardf, forhandlere %>% select(dealer_id, dealer_postnr, kaede, antal_annoncer), by = "dealer_id")
cardf$region = ifelse(as.numeric(cardf$dealer_postnr) < 5000, "Sjælland",
                      ifelse(as.numeric(cardf$dealer_postnr) < 6000, "Fyn", "Jylland"))

#kæde eller selvstændig forhandler
cardf$er_kaede = !is.na(cardf$kaede)

#pris pr. km rækkevidde (hvad koster 1 km rækkevidde?)
cardf$pris_pr_km_raekkevidde = cardf$price / cardf$raekkevidde

#tjek for mærkelige priser (outliers)
cardf %>% filter(price < 100000 | price > 500000) %>% select(carid, price, km, aar, variant)

#første blik på data
cardf %>% group_by(aar) %>% summarise(antal = n(), gns_pris = mean(price, na.rm = TRUE), gns_km = mean(km, na.rm = TRUE))
cardf %>% group_by(region) %>% summarise(antal = n(), gns_pris = mean(price, na.rm = TRUE))
cardf %>% group_by(er_kaede) %>% summarise(antal = n(), gns_pris = mean(price, na.rm = TRUE))
cor(cardf$price, cardf$km, use = "complete.obs")       # hvor meget hænger pris og km sammen?

#DEL 9: GEM

#to tabeller - passer til databasen i opgave 2
saveRDS(cardf, str_c("id4_biler_", Sys.Date(), ".rds"))
saveRDS(forhandlere, str_c("id4_forhandlere_", Sys.Date(), ".rds"))

b$close()
log_close()
