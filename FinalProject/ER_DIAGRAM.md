# JetTurn — Entity Relationship Diagram

**Author:** Murerwa Hornella
**ID:** 28229
**Group:** E
**Course:** INSY 8311 Database Development with PL/SQL

---

```mermaid
erDiagram
    ROLES ||--o{ STAFF : "has"
    STAFF ||--o{ GATE_ASSIGNMENTS : "assigns"
    STAFF ||--o{ FLIGHT_TASKS : "performs"
    STAFF ||--o{ BOARDING_STATUS : "opens"
    STAFF ||--o{ AUDIT_LOG : "performs"

    AIRLINES ||--o{ AIRCRAFT : "owns"
    AIRLINES ||--o{ FLIGHTS : "operates"

    AIRPORTS ||--o{ FLIGHTS : "origin"
    AIRPORTS ||--o{ FLIGHTS : "destination"

    AIRCRAFT ||--o{ FLIGHTS : "assigned to"

    GATES ||--o{ GATE_ASSIGNMENTS : "used in"

    GROUND_TASK_TYPES ||--o{ FLIGHT_TASKS : "defines"

    FLIGHTS ||--o{ GATE_ASSIGNMENTS : "needs"
    FLIGHTS ||--o{ FLIGHT_TASKS : "requires"
    FLIGHTS ||--o| BOARDING_STATUS : "has"
    FLIGHTS ||--o{ FLIGHT_DELAYS : "logs"
    FLIGHTS ||--o{ ALERTS : "triggers"

    DELAY_CODES ||--o{ FLIGHT_DELAYS : "categorizes"

    ROLES {
        NUMBER role_id PK
        VARCHAR role_name
        VARCHAR description
    }
    STAFF {
        NUMBER staff_id PK
        VARCHAR username
        VARCHAR full_name
        NUMBER role_id FK
        VARCHAR status
        VARCHAR shift_code
        DATE hired_date
    }
    AIRLINES {
        VARCHAR airline_code PK
        VARCHAR airline_name
        VARCHAR hub_airport
    }
    AIRPORTS {
        VARCHAR airport_code PK
        VARCHAR airport_name
        VARCHAR country
    }
    AIRCRAFT {
        VARCHAR tail_number PK
        VARCHAR airline_code FK
        VARCHAR aircraft_type
        NUMBER seat_capacity
        CHAR active_flag
    }
    GATES {
        VARCHAR gate_code PK
        VARCHAR terminal
        CHAR international_flag
    }
    GROUND_TASK_TYPES {
        VARCHAR task_type_code PK
        VARCHAR task_description
        NUMBER target_minutes
        CHAR safety_critical
    }
    FLIGHTS {
        NUMBER flight_id PK
        VARCHAR flight_number
        VARCHAR airline_code FK
        VARCHAR tail_number FK
        VARCHAR origin_airport FK
        VARCHAR dest_airport FK
        NUMBER day_of_week
        NUMBER sched_dep_minutes
        NUMBER flight_length_min
        NUMBER turnaround_target_min
        NUMBER delay_flag
        VARCHAR flight_status
        CHAR international_flag
    }
    GATE_ASSIGNMENTS {
        NUMBER assignment_id PK
        NUMBER flight_id FK
        VARCHAR gate_code FK
        NUMBER window_start_min
        NUMBER window_end_min
        NUMBER assigned_by FK
        DATE assigned_at
    }
    FLIGHT_TASKS {
        NUMBER task_id PK
        NUMBER flight_id FK
        VARCHAR task_type_code FK
        NUMBER assigned_staff FK
        DATE started_at
        DATE completed_at
        VARCHAR status
    }
    BOARDING_STATUS {
        NUMBER flight_id PK
        VARCHAR status
        DATE opened_at
        NUMBER opened_by FK
        DATE closed_at
    }
    DELAY_CODES {
        VARCHAR delay_code PK
        VARCHAR description
        VARCHAR severity
    }
    FLIGHT_DELAYS {
        NUMBER delay_id PK
        NUMBER flight_id FK
        VARCHAR delay_code FK
        NUMBER minutes_over
        DATE logged_at
        VARCHAR logged_by
    }
    ALERTS {
        NUMBER alert_id PK
        VARCHAR alert_type
        NUMBER flight_id FK
        VARCHAR priority
        VARCHAR message
        DATE created_at
        CHAR acknowledged
    }
    AUDIT_LOG {
        NUMBER audit_id PK
        VARCHAR action_type
        VARCHAR table_name
        VARCHAR record_id
        VARCHAR old_value
        VARCHAR new_value
        NUMBER performed_by FK
        DATE performed_at
        VARCHAR notes
    }
```
