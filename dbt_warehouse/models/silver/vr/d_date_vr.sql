-- d_date_vr
-- Date dimension generated from VR data bounds.

/*
    CTE: date_bounds
    Goal: Compute min/max dates present in the raw data.
*/
WITH date_bounds AS (
  SELECT
    -- Bound the date spine to the data actually present.
    COALESCE(MIN(departureDate)::DATE, CURRENT_DATE) AS min_date,
    COALESCE(MAX(departureDate)::DATE, CURRENT_DATE) AS max_date
  FROM {{ ref('vr_raw') }}
  WHERE departureDate IS NOT NULL
),

/*
    CTE: date_spine
    Goal: Generate a continuous date range for the dimension.
*/
date_spine AS (
  SELECT
      CAST(range AS DATE) AS date_day
  FROM range(
    (SELECT min_date FROM date_bounds),
    -- Add one day so the max date is included in the range.
    (SELECT max_date FROM date_bounds) + INTERVAL 1 DAY,
    INTERVAL 1 DAY
  )
)

SELECT
  {{ dbt_utils.generate_surrogate_key(['date_day']) }} AS sk_date,
  date_day,
  EXTRACT('year' FROM date_day) AS year,
  EXTRACT('month' FROM date_day) AS month,
  EXTRACT('day' FROM date_day) AS day,
  EXTRACT('dow' FROM date_day) AS day_of_week_iso -- 1=Mon, 7=Sun
FROM date_spine
