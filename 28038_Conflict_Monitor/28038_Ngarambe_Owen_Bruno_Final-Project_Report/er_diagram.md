# Conflict Monitor: Entity Relationship Diagram

**Student:** Ngarambe Owen Bruno

**Student ID:** 28038

The database has 15 tables. This diagram shows the **11 foreign-key relationships** returned by the live Oracle check, organized into the country and alert records, the staging and load records, and the two user-account tables. All 15 tables have primary keys. The account tables do not have a declared foreign key between them; account changes are recorded by a trigger.

## Overview: country, incidents and alerts

```mermaid
%%{init: {"theme":"base","themeVariables":{"primaryColor":"#e4f0f3","primaryTextColor":"#102f3e","primaryBorderColor":"#305362","lineColor":"#62808e","textColor":"#102f3e","mainBkg":"#e4f0f3","attributeBackgroundColorOdd":"#f2f8fa","attributeBackgroundColorEven":"#e4f0f3","tertiaryColor":"#e4f0f3"}}}%%
erDiagram
    COUNTRIES ||--o{ INCIDENTS : "has"
    COUNTRIES ||--o| ALERT_THRESHOLDS : "has"
    COUNTRIES ||--o{ INCIDENT_ALERTS : "has"
    INCIDENT_ALERTS ||--o{ ALERT_REVIEWS : "has"
    COUNTRIES ||--o{ REGIONAL_THRESHOLDS : "has"
    COUNTRIES ||--o{ REGIONAL_ALERTS : "has"
    REGIONAL_ALERTS ||--o{ REGIONAL_ALERT_REVIEWS : "has"
    COUNTRIES ||--o{ THRESHOLD_AUDIT : "has"
    COUNTRIES ||--o{ REGIONAL_THRESHOLD_AUDIT : "has"
```

`ALERT_THRESHOLDS.COUNTRY_ID` is both its primary key and a foreign key, so there can be at most one country-level threshold row per country. `REGIONAL_THRESHOLDS` uses the composite primary key `(COUNTRY_ID, REGION_NAME)` and may have multiple regional thresholds for a country. The diagram shows the foreign keys actually declared in the schema; it does not add a composite foreign key between regional alerts and regional thresholds.

## Staging and data loading

```mermaid
%%{init: {"theme":"base","themeVariables":{"primaryColor":"#e4f0f3","primaryTextColor":"#102f3e","primaryBorderColor":"#305362","lineColor":"#62808e","textColor":"#102f3e","mainBkg":"#e4f0f3","attributeBackgroundColorOdd":"#f2f8fa","attributeBackgroundColorEven":"#e4f0f3","tertiaryColor":"#e4f0f3"}}}%%
erDiagram
    GED_STAGING ||--o| INCIDENT_LOAD_REJECTIONS : "can_have"
    GED_STAGING ||--o| STAGING_LOAD_RESULTS : "can_have"
```

Each rejection or incremental load-result row refers to a staging row. `STAGING_ID` is the primary and foreign key in each of these two result tables, so each table has at most one row for a staging ID. The loader transfers valid staged values into `INCIDENTS`, but the schema does **not** declare a foreign key between those two tables.

## Key columns

The following diagrams show the primary and foreign key columns. They are not a complete list of every column.

```mermaid
%%{init: {"theme":"base","themeVariables":{"primaryColor":"#e4f0f3","primaryTextColor":"#102f3e","primaryBorderColor":"#305362","lineColor":"#62808e","textColor":"#102f3e","mainBkg":"#e4f0f3","attributeBackgroundColorOdd":"#f2f8fa","attributeBackgroundColorEven":"#e4f0f3","tertiaryColor":"#e4f0f3"}}}%%
erDiagram
    COUNTRIES {
        NUMBER country_id PK
        VARCHAR2 country_name
    }
    INCIDENTS {
        NUMBER event_id PK
        NUMBER country_id FK
        NUMBER event_year
        DATE date_start
        DATE date_end
    }
    ALERT_THRESHOLDS {
        NUMBER country_id PK,FK
        NUMBER monthly_limit
    }
    INCIDENT_ALERTS {
        NUMBER alert_id PK
        NUMBER country_id FK
        DATE alert_month
    }
    ALERT_REVIEWS {
        NUMBER review_id PK
        NUMBER alert_id FK
        VARCHAR2 reviewer
        VARCHAR2 decision
    }
    REGIONAL_THRESHOLDS {
        NUMBER country_id PK,FK
        VARCHAR2 region_name PK
    }
    REGIONAL_ALERTS {
        NUMBER alert_id PK
        NUMBER country_id FK
        VARCHAR2 region_name
    }
    REGIONAL_ALERT_REVIEWS {
        NUMBER review_id PK
        NUMBER alert_id FK
    }
    THRESHOLD_AUDIT {
        NUMBER audit_id PK
        NUMBER country_id FK
    }
    REGIONAL_THRESHOLD_AUDIT {
        NUMBER audit_id PK
        NUMBER country_id FK
    }
    COUNTRIES ||--o{ INCIDENTS : "has"
    COUNTRIES ||--o| ALERT_THRESHOLDS : "has"
    COUNTRIES ||--o{ INCIDENT_ALERTS : "has"
    INCIDENT_ALERTS ||--o{ ALERT_REVIEWS : "has"
    COUNTRIES ||--o{ REGIONAL_THRESHOLDS : "has"
    COUNTRIES ||--o{ REGIONAL_ALERTS : "has"
    REGIONAL_ALERTS ||--o{ REGIONAL_ALERT_REVIEWS : "has"
    COUNTRIES ||--o{ THRESHOLD_AUDIT : "has"
    COUNTRIES ||--o{ REGIONAL_THRESHOLD_AUDIT : "has"
```

```mermaid
%%{init: {"theme":"base","themeVariables":{"primaryColor":"#e4f0f3","primaryTextColor":"#102f3e","primaryBorderColor":"#305362","lineColor":"#62808e","textColor":"#102f3e","mainBkg":"#e4f0f3","attributeBackgroundColorOdd":"#f2f8fa","attributeBackgroundColorEven":"#e4f0f3","tertiaryColor":"#e4f0f3"}}}%%
erDiagram
    GED_STAGING {
        NUMBER staging_id PK
        VARCHAR2 source_event_id
    }
    INCIDENT_LOAD_REJECTIONS {
        NUMBER staging_id PK,FK
        NUMBER error_code
        VARCHAR2 error_message
    }
    STAGING_LOAD_RESULTS {
        NUMBER staging_id PK,FK
        VARCHAR2 outcome
    }
    GED_STAGING ||--o| INCIDENT_LOAD_REJECTIONS : "can_have"
    GED_STAGING ||--o| STAGING_LOAD_RESULTS : "can_have"
```

## Account tables without declared foreign keys

| Table | Primary key | Purpose |
| --- | --- | --- |
| `PROJECT_USERS` | `ORACLE_USERNAME` | Project roles and active or inactive status. |
| `ACCOUNT_AUDIT` | `AUDIT_ID` | History of account changes, including who made them and when. |

`PROJECT_USERS_AUDIT_TRG` records account changes in `ACCOUNT_AUDIT`. That trigger is an application relationship, not a foreign-key constraint.

## How the diagram was checked

The table and key definitions are in the project's `sql` folder. The audit-table foreign keys are added by `26_audit_relationships.sql`. A live `USER_CONSTRAINTS` query returned 11 enabled foreign-key relationships, and another query returned 15 tables with primary keys. The diagrams above reflect those results.
