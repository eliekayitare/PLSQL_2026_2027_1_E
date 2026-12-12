```mermaid
erDiagram
    PROVINCE {
        number province_id PK
        string province_name
    }

    DISTRICT {
        number district_id PK
        number province_id FK
        string district_name
    }

    AREA_TYPE {
        number area_type_id PK
        string area_name
    }

    EDUCATION_LEVEL {
        number education_level_id PK
        string education_name
    }

    WATER_SOURCE {
        number water_source_id PK
        string source_name
        number is_clean
    }

    ELECTRICITY_TYPE {
        number electricity_type_id PK
        string electricity_name
    }

    HOUSEHOLD_CLEAN {
        string household_id PK
        number district_id FK
        number area_type_id FK
        number hh_size
    }

    HOUSEHOLD_POVERTY_CLEAN {
        string household_id PK, FK
        string poverty_status
        number consumption
        number quintile
    }

    PERSON_CLEAN {
        string person_id PK
        string household_id FK
        number age
        string sex
        number education_level_id FK
    }

    HOUSEHOLD_SERVICE {
        string household_id PK, FK
        number water_source_id FK
        number electricity_type_id FK
    }

    APP_ROLE {
        number role_id PK
        string role_name
    }

    APP_USER {
        number user_id PK
        string username
        number role_id FK
        string status
    }

    AUDIT_LOG {
        number audit_id PK
        date changed_at
        string changed_by
        string action
        string table_name
        string record_id
        string old_value
        string new_value
    }

    LOAD_REJECT {
        number reject_id PK
        string source_table
        string record_key
        string reason
        string raw_data
        date rejected_at
    }

    POVERTY_PREDICTION {
        number prediction_id PK
        string household_id FK
        string method
        string predicted_status
        date predicted_at
    }

    POVERTY_ALERT {
        number alert_id PK
        string household_id FK
        string message
        date created_at
    }

    PROVINCE ||--o{ DISTRICT : contains
    DISTRICT ||--o{ HOUSEHOLD_CLEAN : locates
    AREA_TYPE ||--o{ HOUSEHOLD_CLEAN : classifies
    HOUSEHOLD_CLEAN ||--o| HOUSEHOLD_POVERTY_CLEAN : has_poverty_record
    HOUSEHOLD_CLEAN ||--o| HOUSEHOLD_SERVICE : has_service_record
    HOUSEHOLD_CLEAN ||--o{ PERSON_CLEAN : includes
    EDUCATION_LEVEL o|--o{ PERSON_CLEAN : describes
    WATER_SOURCE o|--o{ HOUSEHOLD_SERVICE : selected_for
    ELECTRICITY_TYPE o|--o{ HOUSEHOLD_SERVICE : selected_for
    APP_ROLE ||--o{ APP_USER : assigned_to
    HOUSEHOLD_CLEAN ||--o{ POVERTY_PREDICTION : has_predictions
    HOUSEHOLD_CLEAN ||--o{ POVERTY_ALERT : has_alerts
```