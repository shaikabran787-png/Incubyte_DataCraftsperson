# SkyPoints Global Airline Loyalty — Snowflake Data Pipeline POC

## Overview
This repository contains an end-to-end, production-grade data engineering Proof of Concept (POC) built on **Snowflake** for **SkyPoints**, a global airline loyalty program. The architecture is designed to ingest, cleanse, deduplicate, and route **billions of daily member profile and mileage redemption records** into country-specific target tables with automated data quality monitoring and alerting.

---

## Architecture & Data Flow

The pipeline uses a **3-tier Medallion Architecture (`RAW` $\rightarrow$ `STAGING` $\rightarrow$ `MART`)** powered by **Snowflake Dynamic Tables** for declarative, incremental transformations and **Snowflake Alerts** for proactive observability.

```mermaid
flowchart LR
    subgraph External["External Stage (@SKYPOINTS_DEV.RAW.SKYPOINTS_STAGE)"]
        CSV["skypoints_members.csv"]
        JSON["redemptions_raw.json"]
    end

    subgraph RAW["RAW Layer (Immutable Ingestion)"]
        R_MEM["RAW.MEMBERS_RAW"]
        R_RED["RAW.REDEMPTIONS_RAW (VARIANT)"]
    end

    subgraph STAGING["STAGING Layer (Cleansing & Deduplication)"]
        S_MEM["STAGING.DT_MEMBERS_LATEST<br/>(Dynamic Table: Age, Stale_Member,<br/>QUALIFY ROW_NUMBER = 1)"]
    end

    subgraph MART["MART Layer (Country Targets & Facts)"]
        M_USA["MART.TABLE_USA"]
        M_CAN["MART.TABLE_CANADA"]
        M_AUS["MART.TABLE_AUSTRALIA"]
        M_PHL["MART.TABLE_PHILIPPINES"]
        M_RED["MART.FACT_REDEMPTIONS<br/>(Dynamic Table: LATERAL FLATTEN)"]
        M_360["MART.VW_MEMBER_REDEMPTIONS_360"]
    end

    subgraph GOV["GOVERNANCE (Observability)"]
        DQ["GOVERNANCE.VW_DQ_AUDIT_SUMMARY"]
        AL["GOVERNANCE.ALERT_DQ_FAILURE &<br/>ALERT_DYNAMIC_TABLE_HEALTH"]
    end

    CSV -->|COPY INTO| R_MEM
    JSON -->|COPY INTO| R_RED
    R_MEM -->|Incremental Refresh| S_MEM
    S_MEM --> M_USA
    S_MEM --> M_CAN
    S_MEM --> M_AUS
    S_MEM --> M_PHL
    R_RED -->|Incremental Refresh| M_RED
    S_MEM --> M_360
    M_RED --> M_360
    MART --> DQ
    DQ --> AL
```

---

## Key Architectural & Engineering Decisions

### 1. Declarative Incremental Processing with Dynamic Tables
* **Why Dynamic Tables over Streams + Tasks:** When a loyalty member relocates from one country to another (e.g., `USA` $\rightarrow$ `CAN`), traditional pipelines require complex `MERGE` + multi-table `DELETE` orchestration to avoid duplicate active profiles across countries.
* **Automatic Cross-Country Move Handling:** `STAGING.DT_MEMBERS_LATEST` enforces the **"latest record wins"** rule using `QUALIFY ROW_NUMBER() OVER (PARTITION BY member_id ORDER BY flight_dt DESC NULLS LAST, enroll_dt DESC, _loaded_at DESC) = 1`. Downstream country Dynamic Tables (`MART.TABLE_USA`, `MART.TABLE_CANADA`, `MART.TABLE_AUSTRALIA`, `MART.TABLE_PHILIPPINES`) filter directly on `country_code`. When a member moves, Snowflake's incremental refresh engine automatically removes their outdated row from the previous country table and inserts it into the new country table.

### 2. Schema-on-Read Ingestion (`RAW` Layer)
* Member files are ingested into `RAW.MEMBERS_RAW` as `VARCHAR` columns with file metadata (`METADATA$FILENAME`, `METADATA$FILE_ROW_NUMBER`) so malformed dates or truncated leading zeros never fail ingestion.
* Redemption JSON feeds are landed in `RAW.REDEMPTIONS_RAW` as `VARIANT` payloads (`STRIP_OUTER_ARRAY = TRUE`), decoupling upstream schema evolution from ingestion.

### 3. Derived Business Attributes
Computed inside `STAGING.DT_MEMBERS_LATEST`:
* **`AGE`**: Exact age in years calculated from `DOB` (`DATEDIFF('year', dob, CURRENT_DATE())` adjusted for whether the member's birthday has occurred in the current calendar year).
* **`STALE_MEMBER`**: Boolean flag set to `TRUE` when `DATEDIFF('day', flight_dt, CURRENT_DATE()) > 90`.

### 4. Semi-Structured JSON Flattening & Join Strategy
* `MART.FACT_REDEMPTIONS` uses `LATERAL FLATTEN(input => r.raw_payload:redemptions)` to explode nested redemption arrays into relational rows and deduplicates transactions on `txn_id`.
* **Joining Redemptions to Member Profiles:** Rather than scanning across separate country tables (`UNION ALL`) for every analytical query, `MART.VW_MEMBER_REDEMPTIONS_360` joins `MART.FACT_REDEMPTIONS` directly to `STAGING.DT_MEMBERS_LATEST` on `member_id` (which is deduplicated and clustered for billion-row scale).

---

## Source Data Anomalies Identified & Handled
During specification and sample data analysis, the following edge cases were uncovered and handled in the pipeline:

1. **Spec vs. Sample File Column Mismatch (`Post Code`):** The design spec lists 11 columns including `Post Code` at position 9, whereas the sample header and detail records contain 10 columns (`Post Code` omitted). The ingestion mapping aligns directly to the 10-column source structure.
2. **Truncated Leading Zero in `DOB`:** Upstream integer conversion stripped leading zeros from `DOB` (e.g., `03051985` becoming `3051985`). Fixed via `TRY_TO_DATE(LPAD(TRIM(dob), 8, '0'), 'DDMMYYYY')`.
3. **Key Column Definition Discrepancy:** The spec marks `Member Name` as the Key Column instead of `Member ID`. Because names are non-unique and `member_id` is the foreign key in the JSON redemption feed, uniqueness and partitioning are enforced on `member_id`.
4. **Inconsistent Country Code Standards:** Source data mixes ISO-3 (`USA`, `CAN`), ISO-2 (`AU`), and non-standard codes (`PHIL`). Country Dynamic Tables explicitly normalize these filters (e.g., `WHERE country_code IN ('AU', 'AUS')`, `WHERE country_code IN ('PHIL', 'PHL')`).
5. **JSON Key With Whitespace:** The redemption JSON feed uses `"member id"` (with a space) rather than `member_id`, handled safely via quoted identifier extraction (`raw_payload:"member id"::VARCHAR`).

---

## Repository Structure

```text
├── docs/
│   └── architecture_notes.md            # Design trade-offs & billion-row scaling strategy
├── sample_data/
│   ├── skypoints_members.csv            # Sample flat-file member profiles
│   └── redemptions_raw.json             # Sample partner airline JSON redemptions
├── sql/
│   ├── 01_setup/
│   │   └── 01_init_environment.sql      # Warehouse, SKYPOINTS_DEV DB, schemas & stage
│   ├── 02_raw/
│   │   └── 01_load_raw_tables.sql       # File formats, RAW tables & COPY INTO commands
│   ├── 03_transformations/
│   │   ├── 01_dt_staging_members.sql    # STAGING.DT_MEMBERS_LATEST (Age, Stale_Member, Dedup)
│   │   ├── 02_dt_mart_countries.sql     # Country-specific MART Dynamic Tables
│   │   └── 03_dt_fact_redemptions.sql   # LATERAL FLATTEN JSON Dynamic Table & 360 View
│   └── 04_observability/
│       └── 01_dq_and_alerts.sql         # DQ validation audit view & Snowflake Alerts
└── README.md
```

---

## Setup & Execution Guide

1. **Initialize Environment & Stage:**
   Run `sql/01_setup/01_init_environment.sql` to create the compute warehouse, `SKYPOINTS_DEV` database, schemas (`RAW`, `STAGING`, `MART`, `GOVERNANCE`), and `@SKYPOINTS_DEV.RAW.SKYPOINTS_STAGE`.
2. **Upload Sample Files:**
   Upload `sample_data/skypoints_members.csv` and `sample_data/redemptions_raw.json` to `@SKYPOINTS_DEV.RAW.SKYPOINTS_STAGE`.
3. **Load `RAW` Tables:**
   Run `sql/02_raw/01_load_raw_tables.sql` to execute `COPY INTO` for both CSV and JSON feeds.
4. **Deploy Dynamic Tables (`STAGING` & `MART`):**
   Run the scripts in `sql/03_transformations/` to create `STAGING.DT_MEMBERS_LATEST`, the country tables (`MART.TABLE_USA`, `MART.TABLE_CANADA`, `MART.TABLE_AUSTRALIA`, `MART.TABLE_PHILIPPINES`), `MART.FACT_REDEMPTIONS`, and `MART.VW_MEMBER_REDEMPTIONS_360`.
5. **Enable Data Quality & Alerts:**
   Run `sql/04_observability/01_dq_and_alerts.sql` and query `SELECT * FROM GOVERNANCE.VW_DQ_AUDIT_SUMMARY;` to verify all validation checks return `PASS`.

---

## Live Demonstration Checklist

During the walkthrough, the following scenarios can be demonstrated live:
* **End-to-End Ingestion:** Uploading a new batch file to `@SKYPOINTS_STAGE` and watching Dynamic Tables incrementally propagate derived `AGE` and `STALE_MEMBER` flags into `MART`.
* **Cross-Country Relocation ("Latest Record Wins"):** Ingesting an updated record for an existing member (e.g., `223457` moving from `USA` to `CAN`) and verifying automatic removal from `MART.TABLE_USA` and insertion into `MART.TABLE_CANADA`.
* **JSON Flattening & 360 Join:** Querying `MART.VW_MEMBER_REDEMPTIONS_360` to inspect partner airline mileage redemptions enriched with member tier and country attributes.
* **Data Quality & Alerting:** Inspecting `GOVERNANCE.VW_DQ_AUDIT_SUMMARY` and `GOVERNANCE.ALERT_LOG` for mandatory field completeness, cross-country uniqueness, and orphan transaction checks.

---

## How AI Was Used in This Project
* **Edge-Case Discovery:** Used AI to cross-verify the PDF schema table against the raw sample rows, identifying the missing `Post Code` column, stripped leading zero in `DOB`, and `"member id"` space key in JSON.
* **Architecture & SQL Acceleration:** Leveraged AI to evaluate Streams + Tasks vs. Dynamic Tables for cross-country member relocations and generate idempotent Snowflake DDL/DML and validation queries.
* **Verification:** All generated SQL, date-parsing logic, and incremental refresh behaviors were manually tested and validated inside `SKYPOINTS_DEV`.