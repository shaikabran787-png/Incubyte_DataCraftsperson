-- 1. AUTOMATED DATA QUALITY VALIDATION AUDIT VIEW
-- Runs all checks required by Deliverable 5 (Nulls, Uniqueness, Anomalies)
-- ============================================================================
CREATE OR REPLACE VIEW GOVERNANCE.VW_DQ_AUDIT_SUMMARY AS
-- Check 1: Mandatory Field Completeness in Staging
SELECT
    'MANDATORY_FIELDS_CHECK' AS check_name,
    COUNT_IF(member_id IS NULL OR member_name IS NULL OR enroll_dt IS NULL) AS failed_records,
    IFF(failed_records = 0, 'PASS', 'FAIL') AS status
FROM STAGING.DIM_MEMBERS_LATEST

UNION ALL


-- Check 2: Redemption Transaction Uniqueness (txn_id)
SELECT
    'REDEMPTION_TXN_ID_UNIQUENESS' AS check_name,
    COUNT(*) - COUNT(DISTINCT txn_id) AS failed_records,
    IFF(failed_records = 0, 'PASS', 'FAIL') AS status
FROM MART.FACT_REDEMPTIONS

UNION ALL

-- Check 3: Orphan Redemptions (Transactions for unknown member_ids)
SELECT
    'ORPHAN_REDEMPTION_MEMBER_CHECK' AS check_name,
    COUNT_IF(is_orphan_member = TRUE) AS failed_records,
    IFF(failed_records = 0, 'PASS', 'FAIL') AS status
FROM SKYPOINTS_DEV.MART.VW_MEMBER_REDEMPTIONS

UNION ALL

-- Check 5: Negative or Zero Miles Redeemed
SELECT
    'NEGATIVE_MILES_REDEEMED_CHECK' AS check_name,
    COUNT_IF(miles_redeemed <= 0 OR miles_redeemed IS NULL) AS failed_records,
    IFF(failed_records = 0, 'PASS', 'FAIL') AS status
FROM MART.FACT_REDEMPTIONS

UNION ALL

-- Check 6: Unmapped Country Codes (Records dropped from MART country tables)
SELECT
    'UNMAPPED_COUNTRY_CODE_CHECK' AS check_name,
    COUNT(*) AS failed_records,
    IFF(failed_records = 0, 'PASS', 'FAIL') AS status
FROM STAGING.DIM_MEMBERS_LATEST
WHERE country_code NOT IN ('IND', 'IN', 'USA', 'US', 'CAN', 'CA', 'AU', 'AUS', 'PHIL', 'PHL');
