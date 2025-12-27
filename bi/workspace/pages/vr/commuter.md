---
title: Oma Reittityökalu
---

# Asemakohtainen täsmällisyys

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

```stations
select 'HKI' as station_code, 'Helsinki' as label
union all select 'TPE', 'Tampere'
union all select 'SK', 'Seinäjoki'
union all select 'OL', 'Oulu'
union all select 'TKU', 'Turku'
union all select 'JY', 'Jyväskylä'
union all select 'LH', 'Lahti'
union all select 'RI', 'Riihimäki'
union all select 'PSL', 'Pasila'
order by label
```

```commuter_data
select 
    train_number,
    train_type_code || ' ' || CAST(train_number AS INTEGER) as train_name,
    departure_date,
    scheduled_departure,
    CAST(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END AS DOUBLE) as departure_delay_minutes,
    scheduled_arrival,
    stops_in_between
from warehouse.g_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '30' day
order by scheduled_departure desc
```

```kpi_stats
select 
    count(*) as total_trains,
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END)::double as avg_delay_minutes
from warehouse.g_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '30' day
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
    title="Junia (30 pv)" 
  />
</Grid>

## Milloin juna on todennäköisimmin myöhässä?
<small>Keskimääräinen myöhästyminen lähdössä tunneittain (min)</small>

```hourly_profile
select 
    -- scheduled_departure now contains automatic local time conversion (DST aware) from the gold model
    hour(scheduled_departure) as departure_hour,
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as avg_delay
from warehouse.g_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '30' day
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
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as avg_delay,
    max(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as max_delay
from warehouse.g_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '30' day
group by 1
having count(*) >= 3
order by avg_delay asc, trips desc
limit 10
```

```worst_trains
select 
    train_type_code || ' ' || CAST(train_number AS INTEGER) as train_name,
    count(*) as trips,
    avg(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as avg_delay,
    max(CASE WHEN departure_delay_minutes IS NULL THEN NULL ELSE GREATEST(0, departure_delay_minutes) END) as max_delay
from warehouse.g_commuter_routes_vr
where from_station = '${inputs.from_station.value}'
  and to_station = '${inputs.to_station.value}'
  and departure_date >= current_date - interval '30' day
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
  />

  <BarChart 
      data={worst_trains}
      x=train_name
      y=avg_delay
      title="Vältä näitä (suurin viive)"
      yAxisTitle="Viive (min)"
      swapXY=true
      sort=avg_delay
  />
</Grid>

## Viimeisimmät matkat
<DataTable data={commuter_data} search=true rows=10>
  <Column id=departure_date title="Päivä" />
  <Column id=train_name title="Juna" />
  <Column id=scheduled_departure title="Aikataulu (Lähtö)" />
  <Column id=departure_delay_minutes title="Myöhässä (min)" align=right />
</DataTable>
