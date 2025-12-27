{{ config(
    materialized='table'
) }}

WITH raw_stops AS (
    SELECT 
        trainNumber as train_number,
        trainType as train_type_code,
        departureDate as departure_date,
        
        -- Unnest the timeline
        unnest(timeTableRows) as stop
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

parsed_stops AS (
    SELECT
        train_number,
        train_type_code,
        departure_date,
        
        json_extract_string(stop, '$.stationShortCode') as station_code,
        json_extract_string(stop, '$.type') as stop_type, -- 'ARRIVAL' or 'DEPARTURE'
        json_extract_string(stop, '$.trainStopping')::BOOLEAN as stopping,
        
        json_extract_string(stop, '$.scheduledTime')::TIMESTAMPTZ AT TIME ZONE 'Europe/Helsinki' as scheduled_time_local,
        json_extract_string(stop, '$.scheduledTime')::TIMESTAMP as scheduled_time,
        json_extract_string(stop, '$.actualTime')::TIMESTAMP as actual_time,
        date_diff('minute', json_extract_string(stop, '$.scheduledTime')::TIMESTAMP, json_extract_string(stop, '$.actualTime')::TIMESTAMP) as difference_minutes,
        
        -- Generate sequence number based on scheduled time to determine route order
        row_number() OVER (PARTITION BY train_number, departure_date ORDER BY json_extract_string(stop, '$.scheduledTime')::TIMESTAMP) as stop_sequence
    
    FROM raw_stops
)

SELECT
    *
FROM parsed_stops
WHERE stopping = TRUE -- Only care about actual stops for passenger purposes
