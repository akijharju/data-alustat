{{ config(
    materialized='table'
) }}

WITH stops AS (
    SELECT * FROM {{ ref('f_train_stops_vr') }}
)

SELECT
    s1.train_number,
    s1.train_type_code,
    s1.departure_date,
    
    -- Origin
    s1.station_code as from_station,
    s1.scheduled_time_local as scheduled_departure,
    extract(hour from s1.scheduled_time_local) as departure_hour,
    s1.actual_time as actual_departure,
    s1.difference_minutes as departure_delay_minutes,
    
    -- Destination
    s2.station_code as to_station,
    s2.scheduled_time_local as scheduled_arrival,
    s2.actual_time as actual_arrival,
    s2.difference_minutes as arrival_delay_minutes,
    
    -- Trip Attributes
    s2.stop_sequence - s1.stop_sequence as stops_in_between,
    
    -- Is it late? (Departure from origin)
    CASE WHEN s1.difference_minutes > 5 THEN 1 ELSE 0 END as late_departure_5min,
    CASE WHEN s1.difference_minutes > 15 THEN 1 ELSE 0 END as late_departure_15min

FROM stops s1
JOIN stops s2 ON s1.train_number = s2.train_number 
             AND s1.departure_date = s2.departure_date
             AND s1.stop_sequence < s2.stop_sequence

WHERE s1.stop_type = 'DEPARTURE'
  AND s2.stop_type = 'ARRIVAL'
