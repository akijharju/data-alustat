/*
    CTE: raw_trains
    Goal: Pull train-level records and keep the timetable array intact.
*/
WITH raw_trains AS (
    SELECT 
        trainNumber as train_number,
        departureDate as departure_date,
        trainType as train_type,
        timeTableRows as time_table_rows
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

/*
    CTE: route_logic
    Goal: Classify routes using a Tampere-centric rule set.
    Notes: station_codes is derived from the timetable JSON array.
*/
route_logic AS (
    SELECT
        train_number,
        departure_date,
        train_type,
        
        -- Extract all station codes to determine route. 
        -- time_table_rows is JSON[], so we must extract fields.
        list_transform(time_table_rows, x -> json_extract_string(x, '$.stationShortCode')) as station_codes,
        
        -- Identify route based on stops (Tampere-centric demo scope).
        CASE 
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'HKI') THEN 'Tampere-Helsinki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'SK')  THEN 'Tampere-Seinäjoki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'JY')  THEN 'Tampere-Jyväskylä'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'TKU') THEN 'Tampere-Turku'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'OL')  THEN 'Tampere-Oulu'
            
            ELSE 'Muu'
        END as route_name,

        -- Use last timetable row as destination for total delay.
        time_table_rows[len(time_table_rows)] as last_stop_event
    FROM raw_trains
),

/*
    CTE: final_calc
    Goal: Compute SKs and delay metrics at train/day grain.
*/
final_calc AS (
    SELECT
        train_number,
        departure_date,
        train_type as train_type_code,
        route_name,
        
        -- Foreign Keys to Dimensions (star schema).
        {{ dbt_utils.generate_surrogate_key(['departure_date']) }} as sk_date,
        {{ dbt_utils.generate_surrogate_key(['train_type']) }} as sk_train_type,
        {{ dbt_utils.generate_surrogate_key(['route_name']) }} as sk_route,

        -- Manual calculation is more reliable than API-provided differenceInMinutes.
        date_diff('minute', 
            json_extract_string(last_stop_event, '$.scheduledTime')::TIMESTAMP, 
            json_extract_string(last_stop_event, '$.actualTime')::TIMESTAMP
        ) as total_delay_minutes,
        
        -- Scheduled arrival at destination
        json_extract_string(last_stop_event, '$.scheduledTime')::TIMESTAMPTZ AT TIME ZONE 'Europe/Helsinki' as scheduled_arrival_time_local,
        json_extract_string(last_stop_event, '$.scheduledTime')::TIMESTAMP as scheduled_arrival_time,
        json_extract_string(last_stop_event, '$.actualTime')::TIMESTAMP as actual_arrival_time,
        
        -- Route path for filtering (e.g. HKI-PSL-TPE).
        list_aggr(station_codes, 'string_agg', '-') as route_stations

    FROM route_logic
    -- WHERE route_name != 'Muu'  <-- Removed to include all trains
),

/*
    Dimension lookups
    Goal: Keep lineage visible in dbt docs and expose train_type text.
*/
date_dim AS (
    SELECT sk_date
    FROM {{ ref('d_date_vr') }}
),

train_type_dim AS (
    SELECT
        sk_train_type,
        description as train_type
    FROM {{ ref('d_train_type_vr') }}
),

route_dim AS (
    SELECT sk_route
    FROM {{ ref('d_route_vr') }}
)

/*
    Final fact table (train/day grain).
    Left joins preserve row counts while exposing dimension attributes.
*/
SELECT
    final_calc.*,
    train_type_dim.train_type
FROM final_calc
-- Dimension joins are for lineage clarity and to expose train_type text.
LEFT JOIN date_dim ON final_calc.sk_date = date_dim.sk_date
LEFT JOIN train_type_dim ON final_calc.sk_train_type = train_type_dim.sk_train_type
LEFT JOIN route_dim ON final_calc.sk_route = route_dim.sk_route
