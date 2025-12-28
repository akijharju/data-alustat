---
title: Oma Reittityökalu
---

# Asemakohtainen täsmällisyys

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

<Grid cols={2}>
  <Dropdown
    name="from_station"
    title="Mistä (Lähtöasema)"
    data={stations}
    value="station_code"
    label="label"
    defaultValue="TPE"
  />
  <Dropdown
    name="to_station"
    title="Minne (Määränpää / Suunta)"
    data={stations}
    value="station_code"
    label="label"
    defaultValue="HKI"
  />
</Grid>

```day_ranges
select 7 as days, 'Viimeiset 7 päivää' as label
union all select 14 as days, 'Viimeiset 14 päivää'
union all select 30 as days, 'Viimeiset 30 päivää'
order by days
```

```stations
select 'HKI' as station_code, 'Helsinki' as label
union all select 'TPE', 'Tampere'
union all select 'SK', 'Seinäjoki'
union all select 'OL', 'Oulu'
union all select 'TKU', 'Turku'
union all select 'JY', 'Jyväskylä'
union all select 'LH', 'Lahti'
order by label
```

```commuter_data
select 
    train_number,
    train_type_code || ' ' || CAST(train_number AS INTEGER) as train_name,
    departure_date,
    scheduled_departure,
    strftime(scheduled_departure, '%H:%M') as scheduled_departure_time,
    CAST(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END AS DOUBLE) as departure_delay_minutes,
    scheduled_arrival,
    stops_in_between
from warehouse.f_commuter_routes_vr
-- Filter by selected stations and rolling window.
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '${inputs.days.value}' day
order by scheduled_departure desc
```

```kpi_stats
select 
    count(*) as total_trains,
    -- Negative delays are treated as on-time (0).
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END)::double as avg_delay_minutes,
    avg(CAST(late_departure_5min AS DOUBLE)) as late_departure_5min_share,
    avg(CAST(late_departure_15min AS DOUBLE)) as late_departure_15min_share
from warehouse.f_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '${inputs.days.value}' day
```

> **💡 Vinkki**: Käytä tätä työkalua parhaan matkustusajan löytämiseen. "Luotettavimmat" lista näyttää junat, jotka ovat lähes aina sekunnalleen ajallaan. "Vältä näitä" paljastaa ne yksittäiset junavuorot, jotka kerryttävät eniten myöhästymisiä.

## Yhteenveto reitille {inputs.from_station.label} -> {inputs.to_station.label}

<Grid cols={4}>
  <BigValue 
    data={kpi_stats} 
    value=avg_delay_minutes 
    title="Keskim. myöhästyminen lähdössä (min)" 
    fmt=number1
    comparisonValue=2.0
    comparisonTitle="Tavoite 2 min"
    downIsGood=true
  />
  <BigValue 
    data={kpi_stats} 
    value=total_trains 
    title="Junia" 
  />
  <BigValue
    data={kpi_stats}
    value=late_departure_5min_share
    title="Myöhässä >5 min"
    fmt="percent"
  />
  <BigValue
    data={kpi_stats}
    value=late_departure_15min_share
    title="Myöhässä >15 min"
    fmt="percent"
  />
</Grid>

## Milloin juna on todennäköisimmin myöhässä?
<small>Keskimääräinen myöhästyminen lähdössä tunneittain (min)</small>

```hourly_profile
select 
    -- scheduled_departure now contains automatic local time conversion (DST aware) from the gold model
    hour(scheduled_departure) as departure_hour,
    -- Average delay by hour for the selected corridor.
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as avg_delay
from warehouse.f_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '${inputs.days.value}' day
group by 1
order by 1
```

<BarChart 
    data={hourly_profile}
    x=departure_hour
    y=avg_delay
    title="Myöhästymiset kellonajan mukaan"
    xAxisTitle="Lähtötunti"
    yAxisTitle="Viive (min)"
/>

## Mitkä junat ovat luotettavimpia?
<small>Keskimääräinen myöhästyminen lähdössä (min)</small>

```best_trains
select 
    train_type_code || ' ' || CAST(train_number AS INTEGER) as train_name,
    count(*) as trips,
    -- Clamp early arrivals to 0 for reliability ranking.
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as avg_delay,
    max(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as max_delay
from warehouse.f_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '${inputs.days.value}' day
group by 1
having count(*) >= 3
order by avg_delay asc, trips desc
limit 10
```

```worst_trains
select 
    train_type_code || ' ' || CAST(train_number AS INTEGER) as train_name,
    count(*) as trips,
    -- Same metric as best_trains but ordered descending.
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as avg_delay,
    max(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as max_delay
from warehouse.f_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '${inputs.days.value}' day
group by 1
having count(*) >= 3
order by avg_delay desc, trips desc
limit 10
```

<Grid cols={2}>
  <BarChart 
      data={best_trains}
      x=train_name
      y=avg_delay
      title="Luotettavimmat (pienin viive)"
      yAxisTitle="Viive (min)"
      swapXY=true
      sort=avg_delay
      sortOrder=asc
  />

  <BarChart 
      data={worst_trains}
      x=train_name
      y=avg_delay
      title="Vältä näitä (suurin viive)"
      yAxisTitle="Viive (min)"
      swapXY=true
      sort=avg_delay
      sortOrder=desc
  />
</Grid>

## Viimeisimmät matkat
<DataTable data={commuter_data} search=true rows=10>
  <Column id=departure_date title="Päivä" />
  <Column id=train_name title="Juna" />
  <Column id=scheduled_departure_time title="Aikataulu (Lähtö)" />
  <Column id=departure_delay_minutes title="Myöhässä (min)" align=right />
</DataTable>
