-- Station dimension for star-schema
SELECT DISTINCT
  station_short_code
FROM {{ ref('f_stop_vr') }}
WHERE station_short_code IS NOT NULL