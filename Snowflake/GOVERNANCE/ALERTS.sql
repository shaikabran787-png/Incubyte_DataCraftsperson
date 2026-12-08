---ALERT AUDIT LOG TABLE & SNOWFLAKE ALERTS
-- ============================================================================
CREATE OR REPLACE TABLE GOVERNANCE.ALERT_LOG (
    alert_id    VARCHAR(36) DEFAULT UUID_STRING(),
    alert_name  VARCHAR(100),
    severity    VARCHAR(20),
    details     VARCHAR(1000),
    detected_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);


CREATE OR REPLACE ALERT GOVERNANCE.ALERT_DQ_FAILURE
    WAREHOUSE = SKYPOINTS_INGEST_WH
    SCHEDULE = '5 MINUTE'
    IF (EXISTS (
        SELECT 1 FROM GOVERNANCE.VW_DQ_AUDIT_SUMMARY WHERE status = 'FAIL'
    ))
    THEN
        INSERT INTO GOVERNANCE.ALERT_LOG (alert_name, severity, details)
        SELECT
            'ALERT_DQ_FAILURE',
            'HIGH',
            'Failed DQ Check: ' || check_name || ' (' || failed_records || ' records)'
        FROM GOVERNANCE.VW_DQ_AUDIT_SUMMARY
        WHERE status = 'FAIL';

Fires if Dynamic Table refresh fails or falls behind lag SLA
CREATE OR REPLACE ALERT GOVERNANCE.ALERT_DYNAMIC_TABLE_HEALTH
    WAREHOUSE = SKYPOINTS_INGEST_WH
    SCHEDULE = '5 MINUTE'
    IF (EXISTS (
        SELECT 1
        FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY())
        WHERE STATE = 'FAILED'
          AND REFRESH_START_TIME >= DATEADD('minute', -10, CURRENT_TIMESTAMP())
    ))
    THEN
        INSERT INTO GOVERNANCE.ALERT_LOG (alert_name, severity, details)
        SELECT
            'ALERT_DYNAMIC_TABLE_HEALTH',
            'CRITICAL',
            'Dynamic Table refresh failed for ' || NAME || ': ' || STATE_MESSAGE
        FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY())
        WHERE STATE = 'FAILED'
          AND REFRESH_START_TIME >= DATEADD('minute', -10, CURRENT_TIMESTAMP());

-- Resume alerts so they are active
ALTER ALERT GOVERNANCE.ALERT_DQ_FAILURE RESUME;
ALTER ALERT GOVERNANCE.ALERT_DYNAMIC_TABLE_HEALTH RESUME;
