-- d_route
-- Dimension for routes.
-- Contains distinct route names derived from the raw data logic.

/*
    CTE: raw_routes
    Goal: Keep only the timetable array for route classification.
*/
WITH raw_routes AS (
    SELECT 
        timeTableRows
    FROM {{ ref('vr_raw') }}
    WHERE cancelled = FALSE
),

/*
    CTE: parsed_routes
    Goal: Extract station codes from timetable rows.
*/
parsed_routes AS (
    SELECT
        -- Extract only station codes to keep routing logic focused.
        list_transform(timeTableRows, x -> json_extract_string(x, '$.stationShortCode')) as station_codes
    FROM raw_routes
),

/*
    CTE: distinct_route_names
    Goal: Produce unique Tampere-centric route labels for the demo scope.
*/
distinct_route_names AS (
    SELECT DISTINCT
        -- Route classification is rule-based and prioritized by distance.
        CASE 
            -- Tampere-centric routes for the demo scope.
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'HKI') THEN 'Tampere-Helsinki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'SK')  THEN 'Tampere-Seinäjoki'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'JY')  THEN 'Tampere-Jyväskylä'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'TKU') THEN 'Tampere-Turku'
            WHEN list_contains(station_codes, 'TPE') AND list_contains(station_codes, 'OL')  THEN 'Tampere-Oulu'
            
            ELSE 'Muu'
        END as route_name
    FROM parsed_routes
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['route_name']) }} AS sk_route,
    route_name
FROM distinct_route_names
