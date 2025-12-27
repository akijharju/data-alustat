-- d_station_vr
-- Dimension for station codes found in VR data.

/*
    CTE: raw_stations
    Goal: Extract station codes from timetable rows.
*/
WITH raw_stations AS (
    SELECT
        -- Pull station codes from each timetable row.
        json_extract_string(stop.unnest, '$.stationShortCode') as station_code
    FROM {{ ref('vr_raw') }},
    unnest(timeTableRows) as stop
    WHERE cancelled = FALSE
),

/*
    CTE: distinct_stations
    Goal: Keep unique station codes for the dimension.
*/
distinct_stations AS (
    SELECT DISTINCT
        station_code
    FROM raw_stations
    WHERE station_code IS NOT NULL
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['station_code']) }} AS sk_station,
    station_code
FROM distinct_stations
