-- ============================================================================
-- 1. Environment, Compute & Schema Initialization
-- Designed for high-throughput daily ingestion (billions of records/day)
--USING Sysadmin Role
-- ============================================================================
CREATE WAREHOUSE IF NOT EXISTS SKYPOINTS_INGEST_WH
    WAREHOUSE_SIZE = 'MEDIUM'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'Compute warehouse for SkyPoints Streams, Tasks, and Dynamic Tables';

CREATE DATABASE IF NOT EXISTS SKYPOINTS_DB;

USE DATABASE SKYPOINTS_DW;

CREATE SCHEMA IF NOT EXISTS RAW        COMMENT = 'Immutable landing zone for daily flat files and JSON feeds';
CREATE SCHEMA IF NOT EXISTS STAGING    COMMENT = 'Cleansed, typed, and enriched member records';
CREATE SCHEMA IF NOT EXISTS CURATED    COMMENT = 'Country-partitioned target tables and flattened fact tables';
-- CREATE SCHEMA IF NOT EXISTS QUARANTINE COMMENT = 'Malformed or failed DQ records isolated for replay';
-- CREATE SCHEMA IF NOT EXISTS GOVERNANCE COMMENT = 'Data Metric Functions (DMFs), Alerts, and audit logs';

-- File format for pipe-delimited flat file (ingested as single raw line first to prevent load crashes)
CREATE OR REPLACE FILE FORMAT RAW.FF_PIPE_RAW_LINE
    TYPE = 'CSV'
    FIELD_DELIMITER = NONE
    RECORD_DELIMITER = '\n'
    SKIP_HEADER = 0
    TRIM_SPACE = FALSE;

-- File format for daily JSON redemption feed
CREATE OR REPLACE FILE FORMAT RAW.FF_JSON_REDEMPTIONS
    TYPE = 'JSON'
    STRIP_OUTER_ARRAY = TRUE;
