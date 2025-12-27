WITH raw_trains AS (
    SELECT 
        trainNumber as train_number,
        departureDate as departure_date,
        trainType as train_type,
        timeTableRows as time_table_rows
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

route_logic AS (
    SELECT
        train_number,
        departure_date,
        train_type,
        
        -- Extract all station codes to determine route. 
        -- time_table_rows is JSON[], so we must extract fields.
        list_transform(time_table_rows, x -> json_extract_string(x, '$.stationShortCode')) as station_codes,
        
        -- Identify route based on stops
        CASE 
            -- Long distance (Priority 1)
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'OL') THEN 'Helsinki-Oulu'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'ROI') THEN 'Helsinki-Rovaniemi'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'TKU') THEN 'Helsinki-Turku'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'KUP') THEN 'Helsinki-Turku' -- Kupittaa
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'JNS') THEN 'Helsinki-Joensuu'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'KV')  THEN 'Helsinki-Kouvola'
            
            -- Cross-country (Priority 2)
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'PRI') THEN 'Tampere-Pori'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'JY') THEN 'Tampere-Jyväskylä'
            
            -- Mid distance / Core (Priority 3)
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'SK') THEN 'Seinäjoki-Helsinki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'HKI') THEN 'Tampere-Helsinki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'SK')  THEN 'Tampere-Seinäjoki'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'LH')  THEN 'Helsinki-Lahti'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'RI')  THEN 'Helsinki-Riihimäki'
            
            -- Commuter / Local (Priority 4)
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'LEN') THEN 'Kehärata'
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'KLH') THEN 'Helsinki-Kauklahti'
            
            -- Specific logic for "Muu" analysis findings
            WHEN list_contains(station_codes, 'HKI') AND list_contains(station_codes, 'ILR') THEN 'Helsinki-Ilmala' -- Empty trains?
            
            ELSE 'Muu'
        END as route_name,

        -- Get the last stop (destination) for total delay calculation
        time_table_rows[len(time_table_rows)] as last_stop_event
    FROM raw_trains
),

final_calc AS (
    SELECT
        train_number,
        departure_date,
        
        -- Foreign Keys to Dimensions
        {{ dbt_utils.generate_surrogate_key(['departure_date']) }} as sk_date,
        {{ dbt_utils.generate_surrogate_key(['train_type']) }} as sk_train_type,
        {{ dbt_utils.generate_surrogate_key(['route_name']) }} as sk_route,

        -- Use manual calculation for accuracy (replaces API's unreliable differenceInMinutes)
        date_diff('minute', 
            json_extract_string(last_stop_event, '$.scheduledTime')::TIMESTAMP, 
            json_extract_string(last_stop_event, '$.actualTime')::TIMESTAMP
        ) as total_delay_minutes,
        
        -- Scheduled arrival at destination
        json_extract_string(last_stop_event, '$.scheduledTime')::TIMESTAMPTZ AT TIME ZONE 'Europe/Helsinki' as scheduled_arrival_time_local,
        json_extract_string(last_stop_event, '$.scheduledTime')::TIMESTAMP as scheduled_arrival_time,
        json_extract_string(last_stop_event, '$.actualTime')::TIMESTAMP as actual_arrival_time,
        
        -- Route path for filtering (e.g. HKI-PSL-TPE...)
        list_aggr(station_codes, 'string_agg', '-') as route_stations

    FROM route_logic
    -- WHERE route_name != 'Muu'  <-- Removed to include all trains
)

SELECT * FROM final_calc
