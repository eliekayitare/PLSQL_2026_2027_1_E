# Rwanda Agricultural Post-Harvest Loss — Entity Relationship Diagram

**Author:** Kavumbagu Kenny David  **ID:** 28373  **Group:** _  **Course:** INSY 8311 Database Development with PL/SQL

---

17 tables in 6 groups: users and security, reference data, core data, prediction,
monitoring, ETL support. `audit_log` and `prediction_eval` have no foreign keys on purpose.

```mermaid
erDiagram
    %% ---- Users and security ----
    ROLES ||--o{ ROLE_PERMISSIONS : "grants"
    ROLES ||--o{ APP_USERS : "has"

    %% ---- Reference data ----
    PROVINCES ||--o{ DISTRICTS : "contains"
    CROP_CATEGORIES ||--o{ CROPS : "groups"

    %% ---- Core data ----
    DISTRICTS ||--o{ HARVEST_RECORDS : "located in"
    CROPS ||--o{ HARVEST_RECORDS : "grown"
    APP_USERS |o--o{ HARVEST_RECORDS : "enters"
    HARVEST_RECORDS ||--o| LOSS_RECORDS : "reports"
    HARVEST_RECORDS ||--o{ ADVISORY_NOTES : "receives"
    APP_USERS ||--o{ ADVISORY_NOTES : "writes"

    %% ---- Prediction ----
    CROPS ||--o{ LOSS_RATES : "has rate"
    DISTRICTS |o--o{ LOSS_RATES : "has rate"
    HARVEST_RECORDS ||--o{ LOSS_PREDICTIONS : "estimated"

    %% ---- Monitoring ----
    HARVEST_RECORDS ||--o{ LOSS_ALERTS : "triggers"
    APP_USERS |o--o{ LOSS_ALERTS : "closes"

    %% ---- ETL support ----
    LOAD_RUNS ||--o{ LOAD_REJECTS : "rejects"

    ROLES {
        NUMBER role_id PK
        VARCHAR2 role_name UK "ADMIN, OFFICER, FARMER"
    }
    ROLE_PERMISSIONS {
        NUMBER role_id PK, FK
        VARCHAR2 action PK
    }
    APP_USERS {
        NUMBER user_id PK
        VARCHAR2 username UK
        VARCHAR2 password_hash "salt$hash"
        NUMBER role_id FK
        VARCHAR2 status "ACTIVE or INACTIVE"
        DATE created_at
    }
    PROVINCES {
        NUMBER province_id PK
        VARCHAR2 province_name UK
    }
    DISTRICTS {
        NUMBER district_id PK
        VARCHAR2 district_name UK
        NUMBER province_id FK
    }
    CROP_CATEGORIES {
        NUMBER category_id PK
        VARCHAR2 category_name UK
    }
    CROPS {
        NUMBER crop_id PK
        VARCHAR2 crop_name UK
        NUMBER category_id FK
    }
    HARVEST_RECORDS {
        NUMBER record_id PK
        NUMBER source_row_id UK "row in the survey CSV"
        NUMBER segment_id "0 = typed in the app"
        NUMBER farmer_no
        NUMBER plot_no
        NUMBER district_id FK
        NUMBER crop_id FK
        NUMBER plot_area_sqm "must be > 0"
        NUMBER plot_harvest_kg
        NUMBER crop_harvest_kg
        NUMBER sold_kg
        NUMBER household_kg
        NUMBER stored_kg
        NUMBER entered_by FK "empty = survey row"
        DATE created_at
    }
    LOSS_RECORDS {
        NUMBER loss_id PK
        NUMBER record_id FK, UK
        NUMBER total_loss_kg
        NUMBER transport_kg
        NUMBER storage_kg
        NUMBER processing_kg
        NUMBER packaging_kg
        NUMBER sales_kg
        NUMBER harvesting_kg "in the field, not in the total"
    }
    ADVISORY_NOTES {
        NUMBER note_id PK
        NUMBER record_id FK
        NUMBER officer_id FK "an extension officer"
        VARCHAR2 note_text "at least 5 characters"
        DATE created_at
    }
    LOSS_RATES {
        NUMBER rate_id PK
        NUMBER crop_id FK
        NUMBER district_id FK
        NUMBER loss_rate "kg lost / kg harvested"
    }
    PREDICTION_EVAL {
        VARCHAR2 method PK "3 models + CROP_RATE"
        NUMBER test_records
        NUMBER mae_kg
        NUMBER rmse_kg
        NUMBER r2
        NUMBER actual_total_kg
        NUMBER predicted_total_kg
        DATE evaluated_at
    }
    LOSS_PREDICTIONS {
        NUMBER prediction_id PK
        NUMBER record_id FK
        NUMBER predicted_loss_kg
        VARCHAR2 method
        DATE created_at
    }
    LOSS_ALERTS {
        NUMBER alert_id PK
        NUMBER record_id FK
        NUMBER loss_pct
        VARCHAR2 message
        VARCHAR2 status "OPEN or CLOSED"
        DATE created_at
        NUMBER closed_by FK
    }
    AUDIT_LOG {
        NUMBER audit_id PK
        DATE changed_at
        VARCHAR2 changed_by "application user"
        VARCHAR2 action "INSERT, UPDATE or CLOSE"
        VARCHAR2 table_name
        NUMBER record_id
        VARCHAR2 new_value
    }
    LOAD_RUNS {
        NUMBER run_id PK
        DATE started_at
        DATE finished_at
        NUMBER rows_read
        NUMBER rows_loaded
        NUMBER rows_rejected
        VARCHAR2 run_by
    }
    LOAD_REJECTS {
        NUMBER reject_id PK
        NUMBER run_id FK
        VARCHAR2 source_row_id
        VARCHAR2 reason
        VARCHAR2 raw_district
        VARCHAR2 raw_crop
        VARCHAR2 raw_value
    }
```

**Reading the lines:** `||` exactly one, `|o` zero or one, `o{` zero or many.
PK primary key, FK foreign key, UK unique.
