

# Rwanda Agricultural Post-Harvest Loss — Entity Relationship Diagram

**Author:** Kavumbagu Kenny David  **ID:** 28373  

---

The diagram shows the **11 tables that make up the system**: the users and their roles,
the crops and places, and the farmers' harvest data. Six supporting tables used by the
data load, the prediction and the monitoring are listed below the diagrams.

## Overview: how the 11 tables link

```mermaid
erDiagram
    ROLES ||--o{ ROLE_PERMISSIONS : "grants"
    ROLES ||--o{ APP_USERS : "has"
    PROVINCES ||--o{ DISTRICTS : "contains"
    CROP_CATEGORIES ||--o{ CROPS : "groups"
    DISTRICTS ||--o{ HARVEST_RECORDS : "located in"
    CROPS ||--o{ HARVEST_RECORDS : "grown"
    APP_USERS |o--o{ HARVEST_RECORDS : "enters"
    HARVEST_RECORDS ||--o| LOSS_RECORDS : "reports"
    HARVEST_RECORDS ||--o{ ADVISORY_NOTES : "receives"
    APP_USERS ||--o{ ADVISORY_NOTES : "writes"
    HARVEST_RECORDS ||--o{ LOSS_PREDICTIONS : "estimated"
```

## 1. Users and roles

Who can log in, and what each role may do.

```mermaid
erDiagram
    ROLES ||--o{ ROLE_PERMISSIONS : "grants"
    ROLES ||--o{ APP_USERS : "has"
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
```

## 2. Crops and places

Where a harvest comes from (province, district) and what it is (crop, category).

```mermaid
erDiagram
    PROVINCES ||--o{ DISTRICTS : "contains"
    CROP_CATEGORIES ||--o{ CROPS : "groups"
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
```

## 3. Harvest data

Each harvest record is one plot and crop. It has one loss record, the system's loss
estimate, and the extension officers' advice.

```mermaid
erDiagram
    DISTRICTS ||--o{ HARVEST_RECORDS : "located in"
    CROPS ||--o{ HARVEST_RECORDS : "grown"
    APP_USERS |o--o{ HARVEST_RECORDS : "enters"
    HARVEST_RECORDS ||--o| LOSS_RECORDS : "reports"
    HARVEST_RECORDS ||--o{ ADVISORY_NOTES : "receives"
    APP_USERS ||--o{ ADVISORY_NOTES : "writes"
    HARVEST_RECORDS ||--o{ LOSS_PREDICTIONS : "estimated"
    DISTRICTS {
        NUMBER district_id PK
        VARCHAR2 district_name UK
        NUMBER province_id FK
    }
    CROPS {
        NUMBER crop_id PK
        VARCHAR2 crop_name UK
        NUMBER category_id FK
    }
    APP_USERS {
        NUMBER user_id PK
        VARCHAR2 username UK
        VARCHAR2 password_hash "salt$hash"
        NUMBER role_id FK
        VARCHAR2 status "ACTIVE or INACTIVE"
        DATE created_at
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
    LOSS_PREDICTIONS {
        NUMBER prediction_id PK
        NUMBER record_id FK
        NUMBER predicted_loss_kg
        VARCHAR2 method
        DATE created_at
    }
```

## Supporting tables (not in the diagram)

| Table | Used by | Holds |
|---|---|---|
| `load_runs` | data load (ETL) | one row per pipeline run: rows read, loaded, rejected |
| `load_rejects` | data load (ETL) | every rejected survey row with its reason; linked to `load_runs` |
| `loss_rates` | prediction | each crop's loss rate, saved by the prediction notebook |
| `prediction_eval` | prediction | MAE, RMSE and R2 of each prediction method |
| `loss_alerts` | monitoring | an alert when a loss is above the limit; linked to a harvest record and the officer who closes it |
| `audit_log` | monitoring | who did what and when, written by triggers |

**Reading the lines:** `||` exactly one, `|o` zero or one, `o{` zero or many.
PK primary key, FK foreign key, UK unique.
