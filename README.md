# Liikenteen Täsmällisyysmonitori

Tämä projekti on moderni data-alusta, joka analysoi liikennemuotojen täsmällisyyttä avoimen datan perusteella.

## Ongelma, tavoite ja scope

**Ongelma:** Tampereelta lähtevien junien täsmällisyyttä on vaikea arvioida yhtenäisesti, koska data on hajallaan (JSON-payloadit ja aikaleimat) eikä analyysivalmista näkymää ole valmiina. Tavoitteena on vertailla aikataulun ja sen toteuman eroja sekä tunnistaa toistuvat myöhästymiset Tampereen lähtöjen näkökulmasta. Samalla on tärkeää, että tutkiminen onnistuu linjoilla molempiin suuntiin (esim. Tampere-Helsinki ja Helsinki-Tampere).

**Tavoite:** Rakentaa toistettava pipeline, joka tuo raakadatan yhteen, normalisoi sen ja tuottaa yhtenäiset mittarit (esim. myöhästymisprosentit, viiveet, trendit). Lopputulos palvelee sekä dashboardeja että jatkoanalyysiä, ja logiikka on keskitetty dbt-malleihin.

**Scope:**
- **VR:n junaliikenne (ensisijainen fokus):** aikataulut vs. toteuma, viiveet, pysähdykset, reitti- ja vuorokohtainen analyysi.
- **Jäätelöauto (esimerkki toisesta lähteestä):** pysähdysten aikataulun ja toteuman erot, viiveiden trendit.
- **Rajaukset:** Demo korostaa Tampereeseen linkittyviä pääreittejä, mutta rakenne tukee laajennusta uusiin asemiin ja lähteisiin.
- **Kohdeyleisö:** organisaation työntekijät, data-analyytikot ja päätöksentekijät, jotka tarvitsevat vakiomuotoisia mittareita ja selkeän polun lähteestä dashboardiin.

## Dataflow: API -> JSON -> Bronze -> Silver -> Gold

**Ingestion (API -> JSON):**
- VR-ingestor (`src/ingestor/vr_ingestor.py`) hakee Digitraffic API:sta junien päiväkohtaiset tiedot.
- **Endpoint:** `https://rata.digitraffic.fi/api/v1/trains/{YYYY-MM-DD}`
- **Tallennuspolku:** `data/lake/staging/vr/YYYY-MM-DD/live_trains.json`
- **Aikajänne:** rolling window (oletus: viimeiset 30 päivää, loppupäivä = eilinen); vanhempi data siivotaan TTL-ajolla.

**Bronze (raaka JSON -> taulut):**
- `dbt_warehouse/models/bronze/vr/vr_raw.sql` lukee staging JSON -tiedostot DuckDB:hen `read_json`-funktiolla.
- JSON säilytetään mahdollisimman muuttumattomana; `timeTableRows` jätetään nested JSON -muodossa silver-laajennusta varten.
- Bronze on lähteen “yksi yhteen” -kerros, joka varmistaa replikoinnin ilman analytiikkaoletuksia.

**Silver (mallinnus ja puhdistus):**
- dbt muuntaa bronze-taulut analyysikelpoisiksi dimensioksi ja faktoiksi (`d_*`, `f_*`).
- Keskeiset mallit VR:lle:
  - `d_date_vr`, `d_station_vr`, `d_route_vr`, `d_train_type_vr`
  - `f_train_stops_vr` (stop-grain, JSON puretaan stop-tasolle)
  - `f_train_routes_vr` (reittikohtaiset faktat)
  - `f_commuter_routes_vr` (reittiparit Reittityökaluun)
- Silverissä tehdään puhdistus, deduplikointi, aikaleimamuunnokset (Suomen aika) ja liiketoimintasäännöt (viiveet, myöhässä-flagit).

**Gold (aggregaatit ja mittarit):**
- Gold-kerros tuottaa dashboardeille valmiit aggregaatit ja KPI:t.
- Esimerkkejä:
  - `g_punctuality_monitoring_vr` (junaliikenteen mittarit)
  - `jaateloauto_weekly_lateness` (jäätelöauton viivetrendit)

## Sisällysluettelo
1. [Arkkitehtuuri](#arkkitehtuuri)
2. [Ominaisuudet](#ominaisuudet)
3. [Moduulit ja käyttö](#moduulit-ja-käyttö)
4. [Asennus ja konfiguraatio](#asennus-ja-konfiguraatio)
5. [Ajotavat](#ajotavat)
6. [Testaus ja dbt docs](#testaus-ja-dbt-docs)
7. [Linkit](#linkit)

---

## Arkkitehtuuri

Projekti noudattaa medallion-arkkitehtuuria (bronze/silver/gold):
- **Bronze**: raaka data sellaisenaan (as-raw-as-needed).
- **Silver**: puhdistettu data ja tähtimalli (dimensiot `d_*` ja faktat `f_*`).
- **Gold**: lopulliset aggregaatit ja analyysivalmiit näkymät.

Pipeline:
1) **Ingestion**: Python-skriptit hakevat datan API:sta data lakeen.
2) **Load**: raakadata ladataan ja muokataan DuckDB:hen.
3) **Transform**: dbt rakentaa bronze/silver/gold taulut.
4) **BI**: Evidence tekee SQL-kyselyt DuckDB:sta ja renderoi dashboardit.

Data-ikkuna:
- VR-ingestion työkalu hakee oletuksena viimeiset 30 päivää (rolling window) ja siivoaa vanhemmat.

![arkkitehtuuri](images/data_alustat.png)

---

## Ominaisuudet

### 🚆 VR Junaliikenne
- **Tilannekuva**: Tampereen asemaan linkittyvien pääreittien rajattu seuranta ja trendit.
- **Oma reittityökalu**: asemakohtainen haku, parhaat matkustusajat ja junakohtaiset luotettavuusarviot.
- **Aikavyöhyke**: ajat näytetään Suomen ajassa (DST-tietoinen).

### 🍦 Jäätelöauto
- **Pysähdysanalyysi**: aikataulun ja toteuman erot.
- **Reittikohtainen seuranta**: viiveiden kehitys eri autoilla/alueilla.

---

## Moduulit ja käyttö

### Ingestorit (src/ingestor/)
- `vr_ingestor.py`: hakee VR:n junadatan Digitraffic API:sta.
- `jaateloauto.py`: hakee jäätelöautojen aikatauludatan.

### dbt (dbt_warehouse/)
- **Bronze**: raaka data (esim. `vr_raw`).
- **Silver**: tähtimalli (dimensiot `d_*` ja faktat `f_*`).
  - Detail-martti reittityökalulle: `f_commuter_routes_vr` (silver).
- **Gold**: aggregaatit (esim. `g_punctuality_monitoring_vr`, `jaateloauto_weekly_lateness`).

### Evidence (bi/workspace/)
- Dashboardit: `bi/workspace/pages/vr/*.md` ja `bi/workspace/pages/jaateloauto/*.md`
- Datasource: `bi/workspace/sources/warehouse/connection.yaml`

---

## Asennus ja konfiguraatio

### Esivaatimukset
- Python 3.12+
- `uv`
- Docker (Evidencea varten)

### Riippuvuudet
- Suositus: `uv sync` (luo ympäristön `uv.lock`-tiedoston perusteella)
  ```bash
  uv sync
  ```
- Vaihtoehto (jos et käytä `uv.lock`-tiedostoa): 
  ```bash
  uv pip install -r requirements.txt
  ```
- Evidence (kontissa): `bi/workspace/package.json` (asennetaan Docker-kuvaan)

### Konfiguraatiot
- dbt: `dbt_warehouse/profiles.yml` (DuckDB-polku)
- Evidence datasource: `bi/workspace/sources/warehouse/connection.yaml`

---

## Ajotavat

### Automaattinen ajo (suositus)
VR-pipeline:
```bash
bash scripts/run_vr_pipeline.sh
```

Mitä se tekee:
1) Hakee VR-datan (oletus: viimeiset 30 päivää).
2) Siivoaa stagingista vanhemman datan.
3) Ajaa dbt run + dbt test.
4) Generoi dbt docs.
5) Käynnistää Evidence/Docker-palvelut (`docker compose up -d`).

Jäätelöauto-pipeline:
```bash
bash scripts/update_data.sh 2025-12-01
```

### Manuaalinen ajo
1) Datan haku:
```bash
uv run src/ingestor/vr_ingestor.py
uv run src/ingestor/jaateloauto.py
```
2) dbt:
```bash
cd dbt_warehouse
uv run dbt run --select path:models/bronze/vr path:models/silver/vr path:models/gold/vr
uv run dbt test
```
3) Evidence:
```bash
docker compose up -d
```

---

## Testaus ja dbt docs

dbt-testit ajetaan skeemamäärityksistä `dbt_warehouse/models/**/schema.yml` ja ne kattavat mm.:
- `not_null` ja `unique` avain- ja dimensiosarakkeille
- `relationships` (FK-viitteet dimensioihin, esim. VR:n silver-malleissa)

### dbt test
```bash
cd dbt_warehouse
uv run dbt test
```

### dbt docs
```bash
cd dbt_warehouse
uv run dbt docs generate
```

Nginx-palvelin:
```bash
docker compose up -d dbt-docs
```
Docs: http://localhost:8082

---

## Linkit
- https://www.digitraffic.fi/
- https://docs.getdbt.com/
- https://evidence.dev/
- dbt_warehouse/README.md
