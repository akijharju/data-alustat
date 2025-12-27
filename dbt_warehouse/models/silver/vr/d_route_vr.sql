-- d_route
-- Dimension for routes.
-- Contains distinct route names derived from the raw data logic.

WITH raw_routes AS (
    SELECT 
        timeTableRows
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

parsed_routes AS (
    SELECT
        list_transform(timeTableRows, x -> json_extract_string(x, '$.stationShortCode')) as station_codes
    FROM raw_routes
),

distinct_route_names AS (
    SELECT DISTINCT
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
        END as route_name
    FROM parsed_routes
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['route_name']) }} AS sk_route,
    route_name
FROM distinct_route_names
