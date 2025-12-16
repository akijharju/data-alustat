WITH vr AS (
  SELECT *
  FROM read_json(
    '../data/lake/staging/vr/*/live_trains.json',
    columns = {
      -- Train-level fields (top-level)
      "trainNumber":        'INT',
      "departureDate":      'DATE',
      "trainType":          'STRING',
      "trainCategory":      'STRING',
      "operatorShortCode":  'STRING',
      "commuterLineID":     'STRING',
      "runningCurrently":   'BOOLEAN',
      "cancelled":          'BOOLEAN',
      "version":            'BIGINT',

      -- Nested array (keep raw for later expansion)
      "timeTableRows":      'JSON[]'
    }
  )
),

surrogate_key_added AS (
  SELECT
    {{ dbt_utils.generate_surrogate_key(
      ['trainNumber', 'departureDate', 'operatorShortCode']
    ) }} AS sk_vr_train,
    *
  FROM vr
)

SELECT *
FROM surrogate_key_added
