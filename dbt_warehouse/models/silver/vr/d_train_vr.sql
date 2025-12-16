WITH src AS (
  SELECT
    train_number,
    departure_date,
    operator_short_code,

    -- Train attributes (should be stable for a train)
    train_type,
    train_category

  FROM {{ ref('vr_timetable') }}
  WHERE train_number IS NOT NULL
    AND departure_date IS NOT NULL
    AND operator_short_code IS NOT NULL
),

dedup AS (
  SELECT
    *,
    ROW_NUMBER() OVER (
      PARTITION BY train_number, departure_date, operator_short_code
      ORDER BY train_type DESC NULLS LAST
    ) AS rn
  FROM src
)

SELECT
  {{ dbt_utils.generate_surrogate_key([
    'train_number',
    'departure_date',
    'operator_short_code'
  ]) }} AS sk_train,

  train_number,
  departure_date,
  operator_short_code,
  train_type,
  train_category

FROM dedup
WHERE rn = 1
