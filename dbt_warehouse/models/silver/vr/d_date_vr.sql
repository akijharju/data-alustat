-- d_date_vr
-- Simple date dimension.
-- Generates a range of dates covering the likely data period.

WITH date_spine AS (
  SELECT
      CAST(range AS DATE) AS date_day
  FROM range(DATE '2025-01-01', DATE '2026-01-01', INTERVAL 1 DAY)
)

SELECT
  {{ dbt_utils.generate_surrogate_key(['date_day']) }} AS sk_date,
  date_day,
  EXTRACT('year' FROM date_day) AS year,
  EXTRACT('month' FROM date_day) AS month,
  EXTRACT('day' FROM date_day) AS day,
  EXTRACT('dow' FROM date_day) AS day_of_week_iso -- 1=Mon, 7=Sun
FROM date_spine
