-- d_train_type
-- Dimension for train types (IC, S, P, etc.)
-- Source: Distinct types found in vr_raw

/*
    CTE: distinct_types
    Goal: Collect unique train type codes from raw data.
*/
WITH distinct_types AS (
    SELECT DISTINCT trainType AS train_type_code
    FROM {{ ref('vr_raw') }}
    WHERE trainType IS NOT NULL
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['train_type_code']) }} AS sk_train_type,
    train_type_code,
    -- Map short codes to human-readable names for UI/tooling.
    CASE 
        WHEN train_type_code = 'IC'  THEN 'InterCity'
        WHEN train_type_code = 'S'   THEN 'Pendolino'
        WHEN train_type_code = 'P'   THEN 'Pikajuna'
        WHEN train_type_code = 'HL'  THEN 'Lähijuna'
        WHEN train_type_code = 'T'   THEN 'Tavarajuna'
        WHEN train_type_code = 'HV'  THEN 'Huoltojuna'
        WHEN train_type_code = 'TV'  THEN 'Työjuna'
        WHEN train_type_code = 'V'   THEN 'Veturijuna'
        WHEN train_type_code = 'VET' THEN 'Veturijuna'
        WHEN train_type_code = 'VE'  THEN 'Venäjän-yhdysliikenne'
        WHEN train_type_code = 'H'   THEN 'Taajamajuna'
        WHEN train_type_code = 'HDM' THEN 'Taajamajuna (Diesel)'
        WHEN train_type_code = 'HSM' THEN 'Taajamajuna (Sähkö)'
        WHEN train_type_code = 'AE'  THEN 'Allegro'
        WHEN train_type_code = 'MV'  THEN 'Museojuna'
        WHEN train_type_code = 'PY'  THEN 'Yöpikajuna'
        ELSE CONCAT('Muu (', train_type_code, ')')
    END as description
FROM distinct_types
