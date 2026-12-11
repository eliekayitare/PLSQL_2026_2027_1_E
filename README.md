# TMK Transport Management System

<div align="center">

**A complete transport, fleet, cargo, fuel, finance and delivery management system built with Flask and Oracle Database.**

![Platform](https://img.shields.io/badge/Platform-Web-blue)
![Backend](https://img.shields.io/badge/Backend-Flask-0f766e)
![Database](https://img.shields.io/badge/Database-Oracle-red)
![Frontend](https://img.shields.io/badge/Frontend-HTML,CSSandJavaScript-orange)
![Status](https://img.shields.io/badge/Status-Completed-brightgreen)

</div>

## Overview

TMK Transport Management System is an end-to-end academic and operational prototype for managing a transport company.
The system centralizes:
- Fleet and vehicle information
- Drivers and licence eligibility
- Shipments and customers
- Routes and road information
- Trip planning and dispatch
- Fuel consumption and efficiency
- Expense claims
- Invoices and payments
- Operational notifications and audit history
- Role-based system access
lThe application uses Python Flask for the web and API layers and Oracle Database for transactional data, constraints, triggers, packages, views and audit records.

---

## Key Features

### Authentication and Security

- Secure sign-in with username or email
- Scrypt password hashing through Werkzeug
- Flask server-side sessions
- HTTP-only and SameSite session cookies
- Eight-hour permanent session lifetime
- CSRF protection for state-changing operations
- Active/inactive account checks
- Role-based route and API authorization

### Transport Operations

- Update trip statuses
- Update shipment statuses
- Track completed, active, planned, delayed and cancelled trips
- View capacity warnings and cargo utilization
- Validate driver qualification and vehicle capacity
- Protect completed and financially posted trips

### Cashier Operations

- Record fuel consumption for a trip
- Generate dedicated fuel bills
- Review invoice balances
- Record invoice payments
- Prevent payment amounts above the outstanding balance
- Automatically update invoice payment status

### Analytics Dashboard

- Trip status distribution chart
- Fuel consumption and fuel efficiency
- Trip fuel, expense and transport costs
- Outstanding invoice balances
- Delayed trip measurements
- Vehicle capacity warnings
- Live operational indicators

### TMK Assistant

The built-in assistant reads live Oracle values to answer questions about:

- Trip totals and active trips
- Fuel costs and consumption
- Outstanding invoices
- Payments
- Driver and licence requirements
- Recommended operational next steps

---

## Technology Stack

| Layer | Technology |
|---|---|
| Backend | Python 3, Flask |
| Database | Oracle Database Express Edition |
| Database Driver | python-oracledb |
| Authentication | Flask sessions, Werkzeug password hashing |
| Frontend | HTML5, CSS3, JavaScript |
| Charts | Chart.js |
| Data Processing | Python, Pandas, NumPy, GeoPandas, Fiona, Shapely |

---

## Project Structure

```text
PLSQL_2026_2027_1_E/
|-- app/
|   |-- app.py
|   |-- .env
|   |-- requirements.txt
|   |-- appcomponents/
|   |   `-- db.py
|   `-- templates/
|       |-- login.html
|       `-- dashboard.html
|-- database/
|   |-- 01_Create_table.sql
|   |-- 02_staging.sql
|   |-- 03_data_cleaning.sql
|   |-- 04_data_quality_report.sql
|   |-- 05_simulated_data.sql
|   |-- 06_transport_transactions.sql
|   |-- 07_verification_simulation.sql
|   |-- 08_verify_phase_3.sql
|   |-- 30_auth_password_migration.sql
|   |-- 31_trip_status_update_fix.sql
|   |-- 32_audit_action_fix.sql
|   |-- Phase4/
|   `-- Phase5/
|-- documentation/
|   |-- data_source.md
|   `-- system_testing.md
|-- python/
|   |-- analyze_reports.py
|   |-- extract_roads.py
|   `-- inspect_roads.py
|-- data/
|-- README.md
`-- .gitignore
```

---

## Prerequisites

Install or prepare:

- Windows PowerShell
- Python 3.11 or newer
- Oracle Database/XE
- Oracle PDB named `XEPDB1` or a matching custom DSN
- Oracle account with schema privileges
- Git

---

## Oracle Database Setup

Run the SQL scripts in the project using SQLcl, SQL Developer or SQL\*Plus.

The main schema and data scripts should be executed in this order:

```text
01_Create_table.sql
02_staging.sql
03_data_cleaning.sql
04_data_quality_report.sql
05_simulated_data.sql
06_transport_transactions.sql
07_verification_simulation.sql
08_verify_phase_3.sql
Phase4/09_fleet_pkg.sql
Phase4/10_dispatch_pkg.sql
Phase4/11_cargo_pkg.sql
Phase4/12_finance_pkg.sql
Phase4/13_bulk_operations.sql
Phase4/14_test_phase4.sql
Phase5/15_trip_validation_trigger.sql
Phase5/16_fuel_validation_trigger.sql
Phase5/17_expense_validation_trigger.sql
Phase5/18_delivery_validation_trigger.sql
Phase5/19_shipment_status_trigger.sql
Phase5/20_trip_protection_trigger.sql
Phase5/21_audit_trips_trigger.sql
Phase5/22_audit_shipments_trigger.sql
Phase5/23_audit_vehicles_trigger.sql
Phase5/24_audit_payment_trigger.sql
Phase5/25_delayed_trips_view.sql
Phase5/26_fuel_efficiency_view.sql
Phase5/27_trip_cost_view.sql
Phase5/28_outstanding_invoices_view.sql
Phase5/29_test_phase5.sql
30_auth_password_migration.sql
31_trip_status_update_fix.sql
32_audit_action_fix.sql
```

For an existing database created before authentication and status fixes were added, run:

```text
database/30_auth_password_migration.sql
database/31_trip_status_update_fix.sql
database/32_audit_action_fix.sql
```

---

## Application Setup

### 1. Clone the repository

```powershell
git clone https://github.com/eliekayitare/PLSQL_2026_2027_1_E.git
cd PLSQL_2026_2027_1_E
```

### 2. Create or activate the virtual environment

```powershell
.\venv\Scripts\Activate.ps1
```

If the virtual environment is not already available:

```powershell
python -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -r app\requirements.txt
```

### 3. Configure the environment

Create or update `app/.env`:

```env
DB_USER=tmk_user
DB_PASSWORD=your_oracle_password
DB_DSN=localhost:1521/XEPDB1
FLASK_SECRET_KEY=d85a65874901b8fcddf79ae5538008807be0dc2157fc47131f9a728f102de964
```

Generate a strong Flask secret:

```powershell
python -c "import secrets; print(secrets.token_hex(32))"
```

Do not commit `.env` or real database credentials.

### 4. Run the application

```powershell
cd app
..\venv\Scripts\python.exe app.py
```

Open:

```text
http://127.0.0.1:5000
```

---

## Demo Accounts

Simulated accounts use the demonstration password:

```text
tmk123
```

| Username | Role | Typical Operations |
|---|---|---|
| `admin01` | Administrator | Full dashboard and operational access |
| `fleet01` | Fleet Manager | Trip and fleet operations |
| `cargo01` | Cargo Officer | Shipment and trip operations |
| `cashier01` | Cashier | Fuel records, bills and payments |
| `driver01` | Driver | Assigned trip activities |

Driver accounts include `driver01` through `driver25`.

> These accounts contain simulated data and are intended for academic demonstration. Use unique passwords before production deployment.

---

## Role Permissions

| Operation | Administrator | Fleet Manager | Cargo Officer | Cashier | Driver |
|---|---:|---:|---:|---:|---:|
| View analytics | Yes | Yes | Yes | Yes | Yes |
| Update trip status | Yes | Yes | Yes | No | Yes |
| Update shipment status | Yes | No | Yes | No | No |
| Record fuel | Yes | No | No | Yes | No |
| Generate fuel bills | Yes | No | No | Yes | No |
| Record payments | Yes | No | No | Yes | No |
| TMK Assistant | Yes | Yes | Yes | Yes | Yes |

Permissions are enforced by server-side Flask decorators and by Oracle constraints where applicable.

---

## Common Operations

### Update a Trip

1. Sign in with an authorized account.
2. Open **Workspace Actions**.
3. Enter the trip ID or select a trip from the list.
4. Choose the new status.
5. Select **Update trip**.

Completed trips cannot be modified. Database triggers also validate trip capacity and operational constraints.

### Update a Shipment

1. Sign in as an administrator or cargo officer.
2. Enter the shipment ID.
3. Choose a valid sequential status.
4. Select **Update shipment**.

Invalid shipment transitions are rejected by the Oracle trigger.

### Record Fuel

1. Sign in as `cashier01` or an administrator.
2. Open **Cashier Operations**.
3. Enter trip ID, litres, total cost and odometer reading.
4. Save the fuel record.

### Generate a Fuel Bill

1. Select a trip with recorded fuel cost.
2. Select **Generate bill**.
3. The system creates or returns the associated fuel invoice.

### Record a Payment

1. Enter the invoice ID.
2. Enter the payment amount.
3. Enter a unique payment reference.
4. Record the payment.

The payment endpoint rejects negative, zero or over-limit payment amounts.

---

## API Overview

| Method | Endpoint | Description |
|---|---|---|
| `POST` | `/login` | Authenticate a user |
| `POST` | `/logout` | End the current session |
| `GET` | `/api/me` | Return the signed-in user |
| `GET` | `/api/trips` | List trips for operations |
| `PATCH` | `/api/trips/<id>/status` | Update trip status |
| `PATCH` | `/api/shipments/<id>/status` | Update shipment status |
| `GET` | `/api/trip-statistics` | Retrieve trip statistics |
| `GET` | `/api/fuel-statistics` | Retrieve fuel statistics |
| `GET` | `/api/trip-cost-statistics` | Retrieve cost analytics |
| `GET` | `/api/invoice-statistics` | Retrieve invoice analytics |
| `GET` | `/api/delayed-trip-statistics` | Retrieve delayed trip analytics |
| `GET` | `/api/capacity-warnings` | Retrieve capacity warnings |
| `POST` | `/api/cashier/fuel-record` | Save a fuel record |
| `POST` | `/api/cashier/generate-fuel-bill` | Generate a fuel invoice |
| `POST` | `/api/cashier/payments` | Record an invoice payment |
| `POST` | `/api/assistant` | Ask the built-in assistant |

Mutating API calls require authentication and a valid CSRF token.

---

## Testing

The documented test cases are available in:

- [System Testing Report](documentation/system_testing.md)
- [Data Source Documentation](documentation/data_source.md)

Run a Python syntax check:

```powershell
.\venv\Scripts\python.exe -m py_compile app\app.py app\appcomponents\db.py
```

Start the server and test:

```powershell
cd app
..\venv\Scripts\python.exe app.py
```

Then verify:

```text
http://127.0.0.1:5000/login
http://127.0.0.1:5000/dashboard
http://127.0.0.1:5000/db-test
```

---

## Database Components

The Oracle schema includes:

- 18 core application tables
- Identity primary keys
- Foreign key relationships
- Check constraints
- Validation and protection triggers
- Audit history triggers
- Fleet, dispatch, cargo and finance packages
- Delayed trip view
- Fuel efficiency view
- Trip cost view
- Outstanding invoice view
- Simulated transportation transactions

---

## Data Source

Road network information uses the GRID3 COD - Roads v1.0 GeoPackage.

- Coverage: Democratic Republic of the Congo
- Format: GeoPackage
- Licence: Creative Commons Attribution-ShareAlike 4.0
- Source: https://data.grid3.org/datasets/GRID3::grid3-cod-roads-v1-0/about

TMK customers, trips, fuel records and financial transactions are simulated and are not actual company data.

---

## Security Notes

Before a public or production deployment:

- Replace demo passwords
- Store unique password hashes
- Generate a deployment-specific Flask secret
- Enable HTTPS
- Set `SESSION_COOKIE_SECURE=True`
- Restrict database privileges
- Move secrets to a secure secret manager
- Add account lockout and audit logging
- Replace the local Flask server with Gunicorn or a production WSGI server
- Integrate a hosted AI provider only if external data processing is approved

---

## Troubleshooting

### Database connection fails

Check:

- Oracle Database is running
- `DB_USER` exists
- `DB_PASSWORD` is correct
- `DB_DSN` points to the PDB
- Oracle schema privileges are granted

### Login says invalid credentials

Confirm:

- `05_simulated_data.sql` was executed
- `30_auth_password_migration.sql` was executed
- The account status is `active`

### Status update fails

Check:

- The trip or shipment exists
- The account has the required role
- The trip is not already completed
- Shipment transitions follow the required sequence
- Required database triggers are compiled

### Payment or bill fails

Check:

- The invoice or trip exists
- Fuel cost has been recorded
- The payment does not exceed the balance
- The payment reference is unique

---

## Project Status

The Flask application, Oracle schema, dashboards, authentication, role operations, cashier operations, status updates, audit fixes and assistant features are implemented and verified.
