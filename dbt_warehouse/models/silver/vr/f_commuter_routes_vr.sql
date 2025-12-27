/*
    CTE: stops
    Goal: Use stop-grain fact as the base for route pairing.
*/
WITH stops AS (
    SELECT * FROM {{ ref('f_train_stops_vr') }}
),

/*
    Dimension lookups
    Goal: Lineage visibility in docs (no data changes).
*/
date_dim AS (
    SELECT sk_date
    FROM {{ ref('d_date_vr') }}
),

train_type_dim AS (
    SELECT sk_train_type
    FROM {{ ref('d_train_type_vr') }}
),

route_dim AS (
    SELECT sk_route
    FROM {{ ref('d_route_vr') }}
),

station_dim AS (
    SELECT sk_station
    FROM {{ ref('d_station_vr') }}
)

/*
    Final detail-mart (pair grain).
    Each departure stop is paired with later arrivals for the same train/day.
*/
SELECT
    s1.train_number,
    s1.train_type_code,
    s1.departure_date,
    
    -- Origin stop (departure).
    s1.station_code as from_station,
    s1.scheduled_time_local as scheduled_departure,
    extract(hour from s1.scheduled_time_local) as departure_hour,
    s1.actual_time as actual_departure,
    s1.difference_minutes as departure_delay_minutes,
    
    -- Destination stop (arrival).
    s2.station_code as to_station,
    s2.scheduled_time_local as scheduled_arrival,
    s2.actual_time as actual_arrival,
    s2.difference_minutes as arrival_delay_minutes,
    
    -- Stops between origin and destination.
    s2.stop_sequence - s1.stop_sequence as stops_in_between,
    
    -- Is it late? (Departure from origin)
    CASE WHEN s1.difference_minutes > 5 THEN 1 ELSE 0 END as late_departure_5min,
    CASE WHEN s1.difference_minutes > 15 THEN 1 ELSE 0 END as late_departure_15min

FROM stops s1
-- Pair each departure with later arrivals for the same train/date.
JOIN stops s2 ON s1.train_number = s2.train_number 
             AND s1.departure_date = s2.departure_date
             AND s1.stop_sequence < s2.stop_sequence
-- Dimension joins are for docs lineage only.
LEFT JOIN date_dim ON s1.sk_date = date_dim.sk_date
LEFT JOIN train_type_dim ON s1.sk_train_type = train_type_dim.sk_train_type
LEFT JOIN route_dim ON s1.sk_route = route_dim.sk_route
LEFT JOIN station_dim ON s1.sk_station = station_dim.sk_station

WHERE s1.stop_type = 'DEPARTURE'
  AND s2.stop_type = 'ARRIVAL'
