create or replace dynamic table SKYPOINTS_DEV.MART.FACT_REDEMPTIONS(
	TXN_ID,
	MEMBER_ID,
	FEED_DATE,
	TXN_DATE,
	PARTNER_AIRLINE,
	MILES_REDEEMED,
	TXN_STATUS,
	SOURCE_FILE_NAME,
	_LOADED_AT
) target_lag = '5 minutes' refresh_mode = INCREMENTAL initialize = ON_CREATE warehouse = SKYPOINTS_INGEST_WH
 as
SELECT
    f.value:txn_id::VARCHAR(50)                          AS txn_id,
    TRIM(r.raw_payload:"member id"::VARCHAR(18))          AS member_id,
    TRY_TO_DATE(r.raw_payload:feed_date::VARCHAR, 'YYYYMMDD') AS feed_date,
    TRY_TO_DATE(f.value:txn_date::VARCHAR, 'YYYYMMDD')        AS txn_date,
    TRIM(f.value:partner::VARCHAR(100))                   AS partner_airline,
    f.value:miles_redeemed::NUMBER(18,2)                  AS miles_redeemed,
    UPPER(TRIM(f.value:status::VARCHAR(20)))              AS txn_status,
    r.source_file_name,
    r._loaded_at
FROM RAW.REDEMPTIONS_RAW r,
LATERAL FLATTEN(input => r.raw_payload:redemptions) f
WHERE f.value:txn_id IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY f.value:txn_id::VARCHAR
    ORDER BY r._loaded_at DESC
) = 1;
