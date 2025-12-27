# Liikenteen Täsmällisyysmonitori

Tämä projekti on moderni data-alusta, joka analysoi Suomen liikennemuotojen täsmällisyyttä avoimen datan perusteella. Se tarjoaa strategisen tilannekuvan koko maan tasolla ja työkaluja yksittäisten reittien analysointiin. Projekti kattaa tällä hetkellä **VR:n junaliikenteen** ja **Jäätelöautojen** aikataulut.

## Sisällysluettelo
1. [Arkkitehtuuri](#arkkitehtuuri)
2. [Ominaisuudet](#ominaisuudet)
3. [Asennus ja Käyttö](#asennus-ja-käyttö)
4. [Projektin Rakenne](#projektin-rakenne)

---

## Arkkitehtuuri

Projekti noudattaa modernia ELT (Extract, Load, Transform) -arkkitehtuuria:
- **Source**: FinTraffic API (VR) & Jäätelöauto API (JSON).
- **Ingestion**: Python-skriptit (`vr_ingestor.py`, `jaateloauto.py`) hakevat datan ja hallitsevat rullaavaa ikkunaa paikallisessa Data Lakessa.
- **Warehouse**: DuckDB-tietokanta.
- **Transform**: dbt (Data Build Tool) Star Schema -mallinnuksella:
    - **Bronze**: Raaka data.
    - **Silver**: Puhdistetut faktat ja dimensiotaulut. Sisältää automaattisen **DST-aikavyöhykemuunnoksen** (Europe/Helsinki).
    - **Gold**: Valmiit analyysinäkymät (`g_commuter_routes_vr`, `g_punctuality_monitoring_vr`, `jaateloauto_weekly_lateness`).
- **BI / Visualization**: Evidence.dev tuottaa dynaamiset, SQL-pohjaiset dashboardit.

## Ominaisuudet

### 🚆 VR Junaliikenne
*   **Tilannekuva**: Maanlaajuinen täsmällisyysseuranta ja linjakohtaiset trendit.
*   **Oma Reittityökalu**: Asemakohtainen haku, parhaat matkustusajat ja yksittäisten junien luotettavuusarviot.
*   **Automaattinen aikavyöhyke**: Kaikki ajat näytetään Suomen ajassa (DST-tietoinen).

### 🍦 Jäätelöauto
*   **Pysähdysanalyysi**: Seuraa jäätelöautojen pysähdysaikojen toteutumista suhteessa aikatauluun.
*   **Reittikohtainen seuranta**: Analysoi eri autojen ja alueiden viivekehitystä.

---

## Asennus ja Käyttö

### Esivaatimukset
*   Python 3.12+ ja `uv`
*   Docker (Evidenceä varten)

### Automaattinen ajo (Suositeltu)
Projektissa on erilliset putket molemmille datalähteille:
- **VR Pipeline**: `bash scripts/run_vr_pipeline.sh`
- **Jäätelöauto Pipeline**: `bash scripts/update_data.sh [alkupäivä]` (esim. `bash scripts/update_data.sh 2025-12-01`)

Molemmat skriptit hoitavat koko prosessin: Ingestion -> dbt -> Testit -> UI päivitys.

### Manuaalinen ajo
1. **Datan haku**: `uv run src/ingestor/vr_ingestor.py` tai `uv run src/ingestor/jaateloauto.py`
2. **Mallinnus ja testit**: 
   ```bash
   cd dbt_warehouse
   uv run dbt run --select tag:jaateloauto  # Tai tag:vr
   uv run dbt test
   ```
3. **UI:n käynnistys**: `docker compose up -d` (osoitteessa http://localhost:3000)

---

## Projektin Rakenne

- `bi/`: Evidence-dashboardit (`pages/vr/*.md` ja `pages/jäätelöauto/*.md`).
- `data/`: DuckDB-tietokanta ja Data Lake (`lake/staging/`).
- `dbt_warehouse/`: dbt-mallit, testit ja SQL-logiikka.
- `src/ingestor/`: Python-koodi datan keräämiseen.
- `scripts/`: Hallintaskriptit (`run_vr_pipeline.sh`, `update_data.sh`).

---
**Linkit:** [FinTraffic API](https://www.digitraffic.fi/) | [dbt](https://docs.getdbt.com/) | [Evidence](https://evidence.dev/)
