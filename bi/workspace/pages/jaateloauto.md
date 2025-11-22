---
title: Jäätelöauto Lateness
---

```select_asterisk
select * from warehouse.jaateloauto_weekly_lateness
```

```select_unique_trucks
select distinct truck_id from warehouse.jaateloauto_weekly_lateness
```

### Jäätelöauto weekly lateness

<Dropdown 
    data={select_unique_trucks} 
    name=truck_id 
    value=truck_id 
    title="Select a Truck" 
    defaultValue={1}
/>

You have chosen truck: {inputs.truck_id.value}

```select_chosen_truck
select * from warehouse.jaateloauto_weekly_lateness
where truck_id = '${inputs.truck_id.value}'
```

<BarChart 
    data={select_chosen_truck} 
    x=week_monday 
    y=p50_departure_lateness
    y2=p90_departure_lateness
	xFmt="shortdate"
	xAxisTitle="Week"
	yAxisTitle="Minutes"
/>

### Jäätelöauto weekly median lateness by truck

<BarChart 
    data={select_asterisk} 
    x=week_monday 
    y=p50_departure_lateness
    series=truck_id
    type=grouped
    xFmt="shortdate"
    xAxisTitle="Week"
    yAxisTitle="Minutes"
/>

