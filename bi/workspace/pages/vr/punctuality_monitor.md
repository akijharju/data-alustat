---
title: Junaliikenteen Tilannekuva
---

# Tilannekuva

<Grid cols={1}>
  <Dropdown
    name="days"
    title="Aikaväli"
    data={day_ranges}
    value="days"
    label="label"
    defaultValue={30}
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
    defaultValue="TPE-HKI"
  />
</Grid>

```day_ranges
select 7 as days, 'Viimeiset 7 päivää' as label
union all select 14 as days, 'Viimeiset 14 päivää'
union all select 30 as days, 'Viimeiset 30 päivää'
order by days
```

```corridors
with data as (
    select 'TPE-HKI' as id, 'Tampere ↔ Helsinki' as label, 'TPE' as s1, 'HKI' as s2
    union all select 'TPE-SK', 'Tampere ↔ Seinäjoki', 'TPE', 'SK'
    union all select 'TPE-JY', 'Tampere ↔ Jyväskylä', 'TPE', 'JY'
    union all select 'TPE-TKU', 'Tampere ↔ Turku', 'TPE', 'TKU'
    union all select 'TPE-OL', 'Tampere ↔ Oulu', 'TPE', 'OL'
)
select * from data
order by label
```

```base_filtered
SELECT t.* 
FROM warehouse.g_punctuality_monitoring_vr t
JOIN ${corridors} c ON c.id = '${inputs.corridor.value}'
-- Apply the selected corridor and rolling window.
WHERE t.departure_date BETWEEN current_date - interval '${inputs.days.value}' day AND current_date
  AND (t.route_stations LIKE '%' || c.s1 || '%' AND t.route_stations LIKE '%' || c.s2 || '%')
```

## KPI:t

> **💡 Miten näitä lukuja luetaan?**
> * **Täsmällisyys (≤5 min):** Kuinka monta prosenttia junista oli ajallaan tai max 5 min myöhässä.
> * **Keskim. viive:** Kaikkien junien yhteenlaskettu viive jaettuna junien määrällä. Etuajassa saapuvat lasketaan 0-minuuttina.

```kpis
select
  count(*) as total_trains,
  -- On-time rate = 1 - late share.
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
  -- Daily averages for trend charts.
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
  -- Delay profile by arrival hour.
  avg(greatest(0, total_delay_minutes)) as avg_delay
from ${base_filtered}
group by arrival_hour
order by arrival_hour
```

```type_comparison
select
  train_type_code,
  -- On-time rate by train type.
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
-- Focus on notable outliers for demo purposes.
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
