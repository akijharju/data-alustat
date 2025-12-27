/*
    CTE: raw_stops
    Goal: Expand train-level JSON into stop-level rows.
    Notes: DuckDB UNNEST turns each timetable row into one record.
*/
WITH raw_stops AS (
    SELECT 
        trainNumber as train_number,
        trainType as train_type_code,
        departureDate as departure_date,
        
        -- Unnest all timetable rows into stop-level records.
        unnest(timeTableRows) as stop
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

/*
    CTE: route_logic
    Goal: Assign a Tampere-centric route name per train/day.
    Logic: If both station codes exist in the stop list, map to a named route.
*/
route_logic AS (
    SELECT
        trainNumber as train_number,
        departureDate as departure_date,
        list_transform(timeTableRows, x -> json_extract_string(x, '$.stationShortCode')) as station_codes,
        CASE 
            -- Tampere-centric routes for the demo scope.
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'HKI') THEN 'Tampere-Helsinki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'SK')  THEN 'Tampere-Seinäjoki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'JY')  THEN 'Tampere-Jyväskylä'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'TKU') THEN 'Tampere-Turku'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'OL')  THEN 'Tampere-Oulu'
            
            ELSE 'Muu'
        END as route_name
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

/*
    CTE: route_dim/date_dim/train_type_dim/station_dim
    Goal: Pull surrogate keys for star-schema joins and docs lineage.
*/
route_dim AS (
    SELECT
        sk_route,
        route_name
    FROM {{ ref('d_route_vr') }}
),

date_dim AS (
    SELECT
        sk_date
    FROM {{ ref('d_date_vr') }}
),

train_type_dim AS (
    SELECT
        sk_train_type
    FROM {{ ref('d_train_type_vr') }}
),

station_dim AS (
    SELECT
        sk_station,
        station_code
    FROM {{ ref('d_station_vr') }}
),

/*
    CTE: parsed_stops
    Goal: Parse JSON fields and derive delay + stop order.
*/
parsed_stops AS (
    SELECT
        train_number,
        train_type_code,
        departure_date,
        
        -- Extract stop-level fields from the JSON payload.
        json_extract_string(stop, '$.stationShortCode') as station_code,
        json_extract_string(stop, '$.type') as stop_type, -- 'ARRIVAL' or 'DEPARTURE'
        json_extract_string(stop, '$.trainStopping')::BOOLEAN as stopping,
        
        json_extract_string(stop, '$.scheduledTime')::TIMESTAMPTZ AT TIME ZONE 'Europe/Helsinki' as scheduled_time_local,
        json_extract_string(stop, '$.scheduledTime')::TIMESTAMP as scheduled_time,
        json_extract_string(stop, '$.actualTime')::TIMESTAMP as actual_time,
        date_diff('minute', json_extract_string(stop, '$.scheduledTime')::TIMESTAMP, json_extract_string(stop, '$.actualTime')::TIMESTAMP) as difference_minutes,
        
        -- Sequence stops by scheduled time to preserve route order.
        row_number() OVER (PARTITION BY train_number, departure_date ORDER BY json_extract_string(stop, '$.scheduledTime')::TIMESTAMP) as stop_sequence
    
    FROM raw_stops
)

/*
    Final fact table (stop grain).
    Join dimensions for lineage and FK validation.
*/
SELECT
    {{ dbt_utils.generate_surrogate_key(['parsed_stops.departure_date']) }} as sk_date,
    {{ dbt_utils.generate_surrogate_key(['parsed_stops.train_type_code']) }} as sk_train_type,
    station_dim.sk_station,
    route_dim.sk_route,
    parsed_stops.*
FROM parsed_stops
-- Dimension joins are for lineage clarity and FK validation.
LEFT JOIN date_dim
    ON {{ dbt_utils.generate_surrogate_key(['parsed_stops.departure_date']) }} = date_dim.sk_date
LEFT JOIN train_type_dim
    ON {{ dbt_utils.generate_surrogate_key(['parsed_stops.train_type_code']) }} = train_type_dim.sk_train_type
LEFT JOIN station_dim
    ON parsed_stops.station_code = station_dim.station_code
LEFT JOIN route_logic
    ON parsed_stops.train_number = route_logic.train_number
   AND parsed_stops.departure_date = route_logic.departure_date
LEFT JOIN route_dim
    ON route_logic.route_name = route_dim.route_name
WHERE stopping = TRUE -- Only care about actual stops for passenger purposes
