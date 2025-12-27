# Liikenteen Täsmällisyysmonitori

Tämä projekti on moderni data-alusta, joka analysoi Suomen liikennemuotojen täsmällisyyttä avoimen datan perusteella. Nykyiset kokonaisuudet:
- VR:n junaliikenne
- Jäätelöautojen aikataulut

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
2) **Load**: raakadata ladataan DuckDB:hen.
3) **Transform**: dbt rakentaa bronze/silver/gold taulut.
4) **BI**: Evidence lukee DuckDB:sta ja renderoi dashboardit.

Data-ikkuna:
- VR-ingestori hakee oletuksena viimeiset 30 päivää (rolling window) ja siivoaa vanhemmat.

![arkkitehtuuri](images/data_alustat.png)

---

## Ominaisuudet

### 🚆 VR Junaliikenne
- **Tilannekuva**: tamperelaisiin pääreitteihin rajattu seuranta ja trendit.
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
uv run dbt run --select tag:vr
uv run dbt test
```
3) Evidence:
```bash
docker compose up -d
```

---

## Testaus ja dbt docs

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
