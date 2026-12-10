# Delivery Delay & Seller Penalty System — Django API (`backend_django`)

Thin Python + Django REST API backed by **Oracle Database** (`oracledb` Thin Mode).
All business rules, SLA calculations, 48-hour handover strikes/fines, 5-strike suspensions, >3-day buyer delay vouchers, vehicle weight limits, and audit trails execute inside Oracle PL/SQL packages and triggers (`sql/01_schema_and_seed.sql` through `sql/05_readonly_views.sql`).

---

## Architecture Principles

1. **PL/SQL Is Single Source of Truth**: Every write, CRUD, auth, and ETL action calls `PKG_AUTH`, `PKG_CRUD_OPS`, `PKG_SLA_OPS`, or `PKG_ETL_OLIST` passing `p_actor_user_id`, committing only when Oracle succeeds.
2. **Structured `ORA-` Error Surfacing**: `api/services/oracle_service.py` catches `oracledb.DatabaseError`, extracts clean `ORA-20001`–`ORA-20005` / constraint messages without stack trace noise, and returns JSON:
   ```json
   {"ok": false, "error": "Rule Violation: ...", "code": "ORA-20003", "ora_error": "ORA-20003"}
   ```
   so the React `ErrorBanner` renders the exact Oracle rule code and message.
3. **Role-Scoped Reads & RBAC**: All protected endpoints require a signed bearer token (`Authorization: Bearer <token>`), verify live `account_status = 'ACTIVE'` in `APP_USERS`, and scope queries to `ADMIN`, `OFFICER`, `SELLER`, `COURIER`, or `CUSTOMER`.
4. **Database-Only AI Chat (`POST /api/chat`)**: Translates natural-language questions into a single read-only `SELECT` over the 5 allowlisted `V_*` views, enforces a strict SQL firewall and role-scoped row filters, and responds `"This information is not available in our database."` when out of schema or when no rows match.

---

## Setup & Configuration

### 1. Create Virtual Environment & Install Dependencies
From `backend_django/`:
```powershell
python -m venv .venv
.venv\Scripts\pip.exe install -r requirements.txt
```
*(If using Python 3.13 via `uv`: `uv venv --python 3.13 .venv` followed by `uv pip install --python .venv\Scripts\python.exe -r requirements.txt`.)*

### 2. Configure `.env`
Copy `.env.example` to `.env` and fill in your Oracle credentials:
```env
DJANGO_SECRET_KEY=replace-with-a-secure-random-secret-key
DJANGO_DEBUG=True
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1
CORS_ALLOWED_ORIGINS=http://localhost:5173,http://127.0.0.1:5173

ORACLE_USER=your_oracle_user
ORACLE_PASSWORD=your_oracle_password
ORACLE_DSN=localhost:1521/FREEPDB1

AUTH_TOKEN_TTL_SECONDS=43200

# Optional local Ollama or OpenAI-compatible endpoint for AI chat NL->SQL
# Leave blank to use the built-in deterministic schema-locked SQL planner
AI_LLM_BASE_URL=
AI_LLM_MODEL=qwen2.5-coder:7b
AI_LLM_API_KEY=
AI_LLM_TIMEOUT_SECONDS=15
```

> **Note on passwords**: `POST /api/auth/login` and `POST /api/users` hash passwords using lowercase SHA-256 hex before calling `PKG_AUTH.authenticate_user`.

### 3. Start Django & Run Verification Tests
```powershell
.venv\Scripts\python.exe manage.py check
.venv\Scripts\python.exe manage.py test -v 2
.venv\Scripts\python.exe manage.py runserver 8000
```

---

## Connecting the React Frontend (`Frontend/`)

1. In `Frontend/.env` (see `Frontend/.env.example`), verify:
   ```env
   VITE_API_BASE_URL=http://localhost:8000
   ```
2. Ensure `CORS_ALLOWED_ORIGINS` in `backend_django/.env` includes `http://localhost:5173`.
3. Start the frontend from `Frontend/`:
   ```powershell
   npm run dev
   ```

---

## Testing `ORA-2000x` Responses

1. **Sign in (`POST /api/auth/login`)**:
   ```bash
   curl -X POST http://localhost:8000/api/auth/login \
     -H "Content-Type: application/json" \
     -d '{"username":"officer1","password":"your-password"}'
   ```
   - Invalid credentials return **HTTP 401** with `"code": "ORA-20001"`.
   - Blocked/inactive accounts return **HTTP 403** with `"code": "ORA-20001"`.

2. **Weight Limit Violation (`ORA-20003`)**:
   Assigning an order over `20,000g` to a `MOTORBIKE` courier returns **HTTP 400**:
   ```bash
   curl -X POST http://localhost:8000/api/shipments/101/assign-courier \
     -H "Authorization: Bearer <OFFICER_TOKEN>" \
     -H "Content-Type: application/json" \
     -d '{"courier_id": 1, "vehicle_type": "MOTORBIKE"}'
   ```
   Response:
   ```json
   {"ok": false, "error": "Rule Violation: Package weight (25000g) exceeds 20,000g motorbike limit.", "code": "ORA-20003", "ora_error": "ORA-20003"}
   ```

3. **Suspended Seller Block (`ORA-20002` / `ORA-20004`)**:
   - `POST /api/products` or `POST /api/orders` targeting a `SUSPENDED` seller returns **HTTP 400** with `"code": "ORA-20002"`.
   - `POST /api/sellers/<id>/withdraw` on a `SUSPENDED` seller returns **HTTP 400** with `"code": "ORA-20004"`.

---

## API Endpoints

| Method | Path | Allowed Roles | Oracle Backing |
|---|---|---|---|
| `GET` | `/api/health` | Public | Readiness probe |
| `POST` | `/api/auth/login` | Public | `PKG_AUTH.authenticate_user` |
| `POST` | `/api/auth/logout` | Authenticated | Token revocation |
| `GET` | `/api/auth/me` | All active roles | `APP_USERS` + entity lookup |
| `GET` | `/api/overview` | All active roles | `V_ORDER_TRACKING_SUMMARY`, `SLA_PENALTIES_AND_VOUCHERS` |
| `GET` | `/api/orders` | All active roles (scoped) | `ORDERS`, `SHIPMENTS`, `ORDER_ITEMS` |
| `POST` | `/api/orders` | `CUSTOMER`, `ADMIN` | `PKG_CRUD_OPS.place_order` |
| `POST` | `/api/orders/<order_id>/cancel` | `CUSTOMER`, `ADMIN` | `PKG_AUTH.assert_role` + `ORDERS` update |
| `POST` | `/api/shipments/<order_id>/pack` | `SELLER`, `ADMIN` | `PKG_AUTH.assert_role` + `ORDERS` update |
| `POST` | `/api/shipments/<order_id>/assign-courier` | `OFFICER`, `ADMIN` | `PKG_SLA_OPS.assign_courier_to_order` |
| `POST` | `/api/shipments/<order_id>/pickup` | `COURIER`, `ADMIN` | `PKG_SLA_OPS.confirm_carrier_pickup` |
| `POST` | `/api/shipments/<order_id>/deliver` | `COURIER`, `ADMIN` | `PKG_SLA_OPS.record_customer_delivery` |
| `GET` | `/api/products` | All active roles | `PRODUCTS`, `PRODUCT_CATEGORIES` |
| `POST` | `/api/products` | `SELLER`, `ADMIN` | `PKG_CRUD_OPS.create_product` |
| `PUT`/`PATCH` | `/api/products/<product_id>` | `SELLER`, `ADMIN` | `PKG_CRUD_OPS.update_product_price_weight` |
| `DELETE` | `/api/products/<product_id>` | `SELLER`, `ADMIN` | `PKG_AUTH.assert_role` + `PRODUCTS` delete |
| `POST` | `/api/reviews` | `CUSTOMER`, `ADMIN` | `PKG_CRUD_OPS.submit_review` |
| `GET` | `/api/sla-ledger` | `ADMIN`, `OFFICER`, `SELLER`, `CUSTOMER` | `SLA_PENALTIES_AND_VOUCHERS` |
| `POST` | `/api/sellers/<seller_id>/withdraw` | `SELLER`, `ADMIN` | `PKG_SLA_OPS.withdraw_seller_payout` |
| `POST` | `/api/sellers/<seller_id>/reinstate` | `ADMIN` | `PKG_SLA_OPS.reinstate_seller` |
| `POST` | `/api/etl/run` | `OFFICER`, `ADMIN` | `PKG_ETL_OLIST.run_etl_cleaning` |
| `GET` | `/api/etl/rejections` | `ADMIN`, `OFFICER` | `ETL_REJECTED_RECORDS` |
| `GET` | `/api/audit-history` | `ADMIN`, `OFFICER` | `SYSTEM_AUDIT_HISTORY` |
| `GET` | `/api/analytics` | `ADMIN`, `OFFICER`, `SELLER` | `V_*` views + ML (`SHIPMENTS` predictions) |
| `POST` | `/api/chat` | All active roles (scoped) | Allowlisted `V_*` views only |
| `GET`/`POST` | `/api/users` | `ADMIN` | `APP_USERS` + role profiles |
| `PATCH` | `/api/users/<user_id>/status` | `ADMIN` | `PKG_CRUD_OPS.set_user_status` |
