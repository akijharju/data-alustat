---
title: Junaliikenteen Tilannekuva
---

# Tilannekuva

<Grid cols={1}>
  <DateRange
    name="dates"
    title="Aikaväli"
    defaultValue={"Last 30 Days"}
  />
</Grid>

<Grid cols={1}>
  <Dropdown
    name="corridor"
    title="Valitse Linja / Reitti"
    data={corridors}
    value="id"
    label="label"
    multiple={false}
    defaultValue="ALL"
  />
</Grid>

```corridors
with data as (
    select 'ALL' as id, 'Kaikki kaukojunat' as label, '' as s1, '' as s2
    union all select 'HKI-TPE', 'Päärata: Helsinki ↔ Tampere', 'HKI', 'TPE'
    union all select 'TPE-SK',  'Päärata: Tampere ↔ Seinäjoki', 'TPE', 'SK'
    union all select 'SK-OL',   'Päärata: Seinäjoki ↔ Oulu', 'SK', 'OL'
    union all select 'HKI-SK',  'Päärata: Helsinki ↔ Seinäjoki', 'HKI', 'SK'
    union all select 'HKI-TKU', 'Turun rata: Helsinki ↔ Turku', 'HKI', 'TKU'
    union all select 'HKI-LH',  'Lahden rata: Helsinki ↔ Lahti', 'HKI', 'LH'
    union all select 'TPE-JY',  'Keski-Suomi: Tampere ↔ Jyväskylä', 'TPE', 'JY'
)
select * from data
order by (case when id='ALL' then 0 else 1 end), label
```

```base_filtered
SELECT t.* 
FROM warehouse.g_punctuality_monitoring_vr t
JOIN ${corridors} c ON c.id = '${inputs.corridor.value}'
WHERE t.departure_date BETWEEN '${inputs.dates.start}' AND '${inputs.dates.end}'
  AND (
      c.id = 'ALL'
      OR (t.route_stations LIKE '%' || c.s1 || '%' AND t.route_stations LIKE '%' || c.s2 || '%')
  )
```

## KPI:t

> **💡 Miten näitä lukuja luetaan?**
> * **Täsmällisyys (≤5 min):** Kuinka monta prosenttia junista oli ajallaan tai max 5 min myöhässä.
> * **Keskim. viive:** Kaikkien junien yhteenlaskettu viive jaettuna junien määrällä. Etuajassa saapuvat lasketaan 0-minuuttina.

```kpis
select
  count(*) as total_trains,
  1 - (sum(case when is_late_5min = 1 then 1 else 0 end)::double / count(*)) as on_time_rate_5min,
  avg(greatest(0, total_delay_minutes)) as avg_delay,
  quantile_cont(total_delay_minutes, 0.90) as p90_delay
from ${base_filtered}
```

<Grid cols={4}>
  <BigValue data={kpis} value="total_trains" title="Lähtöjä" />
  <BigValue
    data={kpis}
    value="on_time_rate_5min"
    fmt="percent"
    title="Täsmällisyys (≤5 min)"
    comparisonValue={0.90}
    comparisonTitle="Tavoite 90%"
  />
  <BigValue
    data={kpis}
    value="avg_delay"
    fmt="number1"
    title="Keskim. viive (min)"
    downIsGood={true}
  />
  <BigValue
    data={kpis}
    value="p90_delay"
    fmt="number"
    title="P90 viive (min)"
    downIsGood={true}
  />
</Grid>

## Trendit

```daily_trend
select
  departure_date,
  avg(greatest(0, total_delay_minutes)) as avg_delay,
  1 - (sum(case when is_late_5min = 1 then 1 else 0 end)::double / count(*)) as on_time_rate_5min
from ${base_filtered}
group by departure_date
order by departure_date
```

<Grid cols={2}>
  <LineChart
    title="Päivittäinen täsmällisyys (≤5 min)"
    data={daily_trend}
    x="departure_date"
    y="on_time_rate_5min"
    fmt="percent"
  />
  <LineChart
    title="Viiveen kehitys (keskiarvo)"
    data={daily_trend}
    x="departure_date"
    y="avg_delay"
  />
</Grid>

## Ruuhka-ajat ja Junatyypit

```hourly_profile
select
  arrival_hour,
  avg(greatest(0, total_delay_minutes)) as avg_delay
from ${base_filtered}
group by arrival_hour
order by arrival_hour
```

```type_comparison
select
  train_type_code,
  1 - (sum(case when is_late_5min = 1 then 1 else 0 end)::double / count(*)) as on_time_rate
from ${base_filtered}
group by train_type_code
order by on_time_rate desc
```

<Grid cols={2}>
  <LineChart
    title="Saapumistunnin vaikutus (keskiarvo)"
    data={hourly_profile}
    x="arrival_hour"
    y="avg_delay"
  />
  <BarChart
    title="Täsmällisyys tyypeittäin (≤5 min)"
    data={type_comparison}
    x="train_type_code"
    y="on_time_rate"
    fmt="percent"
  />
</Grid>

## Pahimmat poikkeamat

```deviations
select
  departure_date,
  train_number,
  train_type,
  route_name,
  total_delay_minutes,
  scheduled_arrival_time
from ${base_filtered}
where total_delay_minutes > 15
order by total_delay_minutes desc
limit 50
```

<DataTable data={deviations} search={true} rows={10}>
  <Column id="departure_date" title="Päivä" />
  <Column id="train_number" title="Juna" />
  <Column id="train_type" title="Tyyppi" />
  <Column id="route_name" title="Reitti" />
  <Column id="total_delay_minutes" title="Viive (min)" align="right" />
</DataTable>
