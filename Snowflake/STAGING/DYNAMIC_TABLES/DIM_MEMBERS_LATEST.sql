create or replace dynamic table SKYPOINTS_DEV.STAGING.DIM_MEMBERS_LATEST(
	MEMBER_ID,
	MEMBER_NAME,
	ENROLL_DT,
	FLIGHT_DT,
	TIER_CODE,
	AGENT_NAME,
	STATE_CODE,
	COUNTRY_CODE,
	DOB,
	AGE,
	IS_ACTIVE,
	STALE_MEMBER,
	LAST_UPDATED_AT
) target_lag = '5 minutes' refresh_mode = FULL initialize = ON_CREATE warehouse = SKYPOINTS_INGEST_WH
 as
WITH cleaned AS (
    SELECT
        TRIM(member_id) AS member_id,
        TRIM(member_name) AS member_name,
        TRY_TO_DATE(TRIM(enrollment_date), 'YYYYMMDD') AS enroll_dt,
        TRY_TO_DATE(TRIM(last_flight_date), 'YYYYMMDD') AS flight_dt,
        UPPER(TRIM(tier_code)) AS tier_code,
        TRIM(agent_name) AS agent_name,
        UPPER(TRIM(state)) AS state_code,
        UPPER(TRIM(country)) AS country_code,
        -- Repairs missing leading zero in DOB (e.g., '3051985' -> '03051985')
        TRY_TO_DATE(LPAD(TRIM(dob), 8, '0'), 'DDMMYYYY') AS dob,
        UPPER(TRIM(is_active)) AS is_active,
        source_file_name,
        _loaded_at
    FROM RAW.MEMBERS_RAW
    WHERE NULLIF(TRIM(member_id), '') IS NOT NULL
      AND NULLIF(TRIM(member_name), '') IS NOT NULL
      AND TRY_TO_DATE(TRIM(enrollment_date), 'YYYYMMDD') IS NOT NULL
)
SELECT
    member_id,
    member_name,
    enroll_dt,
    flight_dt,
    tier_code,
    agent_name,
    state_code,
    country_code,
    dob,
    -- Derived Column 1: Exact Age from DOB
    DATEDIFF('year', dob, CURRENT_DATE())
        - IFF(DATE_FROM_PARTS(YEAR(CURRENT_DATE()), MONTH(dob), DAY(dob)) > CURRENT_DATE(), 1, 0) AS age,
    is_active,
    -- Derived Column 2: Stale_Member flag where days since Flight_Date > 90
    IFF(flight_dt IS NOT NULL AND DATEDIFF('day', flight_dt, CURRENT_DATE()) > 90, TRUE, FALSE) AS stale_member,
    _loaded_at AS last_updated_at
FROM cleaned
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY member_id
    ORDER BY flight_dt DESC NULLS LAST, enroll_dt DESC, _loaded_at DESC
) = 1;
