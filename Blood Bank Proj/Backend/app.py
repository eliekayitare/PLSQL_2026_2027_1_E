
from pathlib import Path
from typing import Literal, Optional

from fastapi import FastAPI, HTTPException, Query, Depends, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
import oracledb
from pydantic import BaseModel, Field

from Backend.db import ROLE_CONFIG, ROLE_CODE_MAP, db_cursor, ping_database, rows_to_dicts

from Backend.auth import authenticate_user, create_session, get_session_user, revoke_session

from Backend import analytics
from Backend import operations
from Backend import ai_assistant

BASE_DIR = Path(__file__).resolve().parent.parent
FRONTEND_DIR = BASE_DIR / "frontend"

app = FastAPI(title="Rwanda Blood Supply & Stock-Out Risk API", version="1.1.0")



RoleKey = Literal["admin", "bb_officer", "clinician", "ai_viewer"]


class RoleLoginRequest(BaseModel):
    username: str = Field(min_length=1, max_length=100)
    password: str = Field(min_length=1, max_length=256)


def current_user(request: Request):
    user = get_session_user(request.cookies.get("bsorms_session", ""))
    if not user or user["role_code"] not in ROLE_CODE_MAP:
        raise HTTPException(401, "Please sign in.")
    return user


def current_role(user=Depends(current_user)):
    return ROLE_CODE_MAP[user["role_code"]]


@app.middleware("http")
async def protect_requests(request: Request, call_next):
    if request.method == "POST" and request.url.path.startswith("/api/"):
        from fastapi.responses import JSONResponse
        origin = request.headers.get("origin")
        expected = f"{request.url.scheme}://{request.url.netloc}"
        if origin != expected:
            return JSONResponse({"detail": "Same-origin request required."}, status_code=403)
    response = await call_next(request)
    if request.url.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
    return response


class ForecastRunRequest(BaseModel):
    days_ahead: int = Field(default=7, ge=1, le=30)
    auto_replenish: bool = True


class TransfusionCreateRequest(BaseModel):
    unit_id: int
    facility_id: int
    recipient_ref: str = Field(..., min_length=2, max_length=60)
    recipient_blood_grp: str = Field(..., pattern="^(A|B|AB|O)[+-]$")
    emergency_yn: Literal["Y", "N"] = "N"
    issued_by_user_id: Optional[int] = None


class DispatchStatusRequest(BaseModel):
    dispatch_id: int
    dispatch_status: Literal["PLANNED", "LAUNCHED", "IN_FLIGHT", "DELIVERED", "FAILED", "CANCELLED"]


class QARequest(BaseModel):
    question: str = Field(..., min_length=2, max_length=1000)


def require_capability(role: RoleKey, capability: str) -> dict:
    cfg = ROLE_CONFIG[role]
    if not cfg.get(capability):
        raise HTTPException(
            status_code=403,
            detail=f"Role '{cfg['label']}' ({cfg['db_role']}) does not have permission for this action.",
        )
    return cfg


@app.get("/")
def serve_index():
    index_file = FRONTEND_DIR / "index.html"
    if index_file.exists():
        return FileResponse(index_file)
    return {"message": "Blood Supply API running. Place frontend/index.html to serve the UI."}


@app.get("/api/health")
def health_check():
    try:
        db_info = ping_database()
        return {"status": "ok"}
    except Exception as exc:
        raise HTTPException(status_code=500, detail="Database operation failed.")


@app.post("/api/auth/login")
def role_login(req: RoleLoginRequest, request: Request, response: Response):
    user = authenticate_user(req.username, req.password)
    if not user or user["role_code"] not in ROLE_CODE_MAP:
        raise HTTPException(401, "Invalid credentials or unavailable account.")
    revoke_session(request.cookies.get("bsorms_session", ""))
    token = create_session(user["user_id"])
    response.set_cookie("bsorms_session", token, httponly=True, samesite="strict",
                        secure=request.url.scheme == "https", max_age=28800)
    return {"authenticated": True, "role_key": ROLE_CODE_MAP[user["role_code"]]}


@app.post("/api/auth/logout")
def logout(request: Request, response: Response):
    revoke_session(request.cookies.get("bsorms_session", ""))
    response.delete_cookie("bsorms_session")
    return {"authenticated": False}


@app.get("/api/auth/me")
def me(user=Depends(current_user)):
    return {"role_key": ROLE_CODE_MAP[user["role_code"]], "username": user["username"]}


@app.get("/api/summary")
def get_summary(role: RoleKey = Depends(current_role)):
    try:
        with db_cursor() as (_, cur):
            cur.execute("SELECT * FROM vw_ai_blood_supply_summary")
            summary_rows = rows_to_dicts(cur)

            cur.execute(
                """
                SELECT 'FACILITIES' AS entity, COUNT(*) AS total FROM facilities
                UNION ALL SELECT 'DONORS', COUNT(*) FROM donors
                UNION ALL SELECT 'BLOOD_UNITS', COUNT(*) FROM blood_units
                UNION ALL SELECT 'REPLENISHMENT_ORDERS', COUNT(*) FROM replenishment_orders
                UNION ALL SELECT 'ZIPLINE_DISPATCHES', COUNT(*) FROM zipline_dispatches
                UNION ALL SELECT 'TRANSFUSIONS', COUNT(*) FROM blood_transfusion_records
                """
            )
            counts = {r["entity"].lower(): r["total"] for r in rows_to_dicts(cur)}

            return {
                "role": ROLE_CONFIG[role],
                "summary": summary_rows[0] if summary_rows else {},
                "counts": counts,
            }
    except oracledb.Error as exc:
        raise HTTPException(status_code=400, detail="Database operation failed.")


@app.get("/api/stock-risk")
def get_stock_risk(
    role: RoleKey = Depends(current_role),
    risk_band: Optional[str] = None,
    limit: int = Query(default=25, ge=1, le=200),
):
    try:
        with db_cursor() as (_, cur):
            cur.execute("SELECT * FROM vw_facility_stock_risk WHERE ROWNUM <= :lim", {"lim": limit})
            rows = rows_to_dicts(cur)
            if risk_band:
                rows = [r for r in rows if str(r.get("risk_band", "")).upper() == risk_band.upper()]
            return {"role": ROLE_CONFIG[role], "rows": rows[:limit]}
    except oracledb.Error as exc:
        raise HTTPException(status_code=400, detail="Database operation failed.")


@app.get("/api/dispatches")
def get_dispatches(
    role: RoleKey = Depends(current_role),
    limit: int = Query(default=25, ge=1, le=100),
):
    try:
        with db_cursor() as (_, cur):
            cur.execute("SELECT * FROM vw_zipline_dispatch_ops WHERE ROWNUM <= :lim", {"lim": limit})
            return {"role": ROLE_CONFIG[role], "rows": rows_to_dicts(cur)}
    except oracledb.Error as exc:
        raise HTTPException(status_code=400, detail="Database operation failed.")


@app.post("/api/qa/ask")
def ask_live_readonly_qa(req: QARequest, role: RoleKey = Depends(current_role)):
    require_capability(role, "can_view_analytics")
    try:
        return ai_assistant.ask(req.question.strip())
    except ai_assistant.AssistantBusy:
        raise HTTPException(429, "AI is busy. Please try again shortly.")
    except oracledb.Error:
        raise HTTPException(500, "Oracle analytics query failed.")
    except Exception:
        raise HTTPException(502, "Ollama request failed. Check the local server and model.")


@app.get("/api/officer/console")
def get_officer_console(role: RoleKey = Depends(current_role)):
    require_capability(role, "can_write_inventory")
    try:
        with db_cursor() as (_, cur):
            cur.execute(
                """
                SELECT unit_id,
                       unit_code,
                       blood_group,
                       unit_status,
                       collection_date,
                       expiry_date
                  FROM blood_units
                 ORDER BY unit_id DESC
                 FETCH FIRST 20 ROWS ONLY
                """
            )
            units = rows_to_dicts(cur)

            cur.execute("SELECT * FROM inventory_audit_log WHERE ROWNUM <= 15")
            audit_logs = rows_to_dicts(cur)

            cur.execute(
                """
                SELECT facility_id, facility_code, facility_name
                  FROM facilities
                 ORDER BY facility_id
                 FETCH FIRST 50 ROWS ONLY
                """
            )
            facilities = rows_to_dicts(cur)

            return {
                "units": units,
                "audit_logs": audit_logs,
                "facilities": facilities,
            }
    except oracledb.Error as exc:
        raise HTTPException(status_code=400, detail="Database operation failed.")


@app.post("/api/officer/run-forecast")
def run_forecast(req: ForecastRunRequest, role: RoleKey = Depends(current_role)):
    require_capability(role, "can_run_forecast")
    raise HTTPException(409, "Legacy operation paused until simulation validation is complete.")


@app.post("/api/officer/dispatch-status")
def update_dispatch_status(req: DispatchStatusRequest, role: RoleKey = Depends(current_role)):
    require_capability(role, "can_manage_dispatch")
    raise HTTPException(409, "Legacy operation paused until simulation validation is complete.")


class BloodRequestInput(BaseModel):
    blood_group: Literal["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"]
    requested_units: int = Field(gt=0, le=100000, strict=True)
    priority_level: Literal["NORMAL", "HIGH", "URGENT"] = "NORMAL"


@app.get("/api/clinician/requests")
def list_requests(user=Depends(current_user)):
    if user["role_code"] != "HOSPITAL_CLINICIAN" or user["facility_id"] is None:
        raise HTTPException(403, "Assigned clinician required.")
    with db_cursor() as (_, cur):
        cur.execute("""SELECT request_id, request_ref, blood_group, requested_units,
                       approved_units, priority_level, request_status, request_date
                       FROM blood_requests WHERE facility_id = :fid
                       AND data_source = 'SIMULATED' ORDER BY request_id DESC
                       FETCH FIRST 50 ROWS ONLY""", {"fid": user["facility_id"]})
        return {"rows": rows_to_dicts(cur)}


@app.post("/api/clinician/requests")
def create_request(req: BloodRequestInput, user=Depends(current_user)):
    if user["role_code"] != "HOSPITAL_CLINICIAN" or user["facility_id"] is None:
        raise HTTPException(403, "Assigned clinician required.")
    try:
        with db_cursor(autocommit=True) as (_, cur):
            out_id = cur.var(oracledb.NUMBER)
            cur.callproc("BLOOD_REQUEST_PKG.CREATE_REQUEST", [user["user_id"], user["facility_id"], req.blood_group, req.requested_units, req.priority_level, out_id])
            return {"request_id": int(out_id.getvalue()), "message": "Simulated request created."}
    except oracledb.Error:
        raise HTTPException(400, "Request rejected by database rules.")


if FRONTEND_DIR.exists():
    app.mount("/static", StaticFiles(directory=str(FRONTEND_DIR)), name="static")


# ==========================================
# BSORMS ANALYTICS API
# ==========================================

@app.get("/api/analytics/overview")
def analytics_overview(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_dashboard_overview()


@app.get("/api/analytics/donors")
def analytics_donors(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_donor_analytics()


@app.get("/api/analytics/inventory")
def analytics_inventory(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_inventory_analytics()


@app.get("/api/analytics/stock-risk")
def analytics_stock_risk(
    risk_level: Optional[
        Literal[
            "STOCK_OUT",
            "CRITICAL",
            "HIGH",
            "MODERATE",
            "LOW"
        ]
    ] = None,
    role=Depends(current_role)
):
    require_capability(role, "can_view_analytics")

    return {
        "rows": analytics.get_stockout_risk(risk_level),
        "summary": analytics.get_risk_summary(),
        "data_source": "SIMULATED"
    }


@app.get("/api/analytics/forecasting")
def analytics_forecasting(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_forecast_analytics()


@app.get("/api/analytics/wastage")
def analytics_wastage(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_wastage_analytics()


@app.get("/api/analytics/replenishment")
def analytics_replenishment(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_replenishment_analytics()


@app.get("/api/analytics/distribution")
def analytics_distribution(role=Depends(current_role)):
    require_capability(role, "can_view_analytics")
    return analytics.get_distribution_analytics()


@app.get("/api/analytics/facilities")
def analytics_facilities(
    monitored_only: bool = False,
    role=Depends(current_role)
):
    require_capability(role, "can_view_analytics")

    return {
        "rows": analytics.get_facility_map(monitored_only)
    }


@app.get("/api/analytics/audit")
def analytics_audit(role=Depends(current_role)):
    require_capability(role, "can_view_audit")

    return {
        "rows": analytics.get_audit_logs()
    }


# ==========================================
# BUSINESS OPERATIONS API
# ==========================================

class RequestReviewInput(BaseModel):
    decision: Literal["APPROVED", "REJECTED"]
    approved_units: int = Field(
        default=0, ge=0, le=99999, strict=True
    )


class ReplenishmentInput(BaseModel):
    request_id: int = Field(gt=0, strict=True)


class DeliveryCreateInput(BaseModel):
    order_id: int = Field(gt=0, strict=True)
    eta_minutes: int = Field(
        default=180, gt=0, le=99999, strict=True
    )


class DeliveryActionInput(BaseModel):
    action: Literal["DISPATCH", "COMPLETE", "CANCEL"]


def execute_operation(function, *args):
    try:
        return function(*args)

    except PermissionError:
        raise HTTPException(
            status_code=403,
            detail="Permission denied."
        )

    except oracledb.Error as exc:
        error = exc.args[0]
        code = getattr(error, "code", 0)

        if 20010 <= code <= 20012:
            raise HTTPException(
                status_code=403,
                detail="Database access denied."
            )

        if 20000 <= code <= 20999:
            raise HTTPException(
                status_code=409,
                detail="Operation rejected by database business rules."
            )

        raise HTTPException(
            status_code=500,
            detail="Database operation failed."
        )


@app.get("/api/operations/requests")
def api_list_requests(user=Depends(current_user)):

    return {
        "rows": execute_operation(
            operations.list_blood_requests,
            user
        )
    }


@app.post("/api/operations/requests")
def api_create_request(
    req: BloodRequestInput,
    user=Depends(current_user)
):
    return execute_operation(
        operations.create_blood_request,
        user,
        req.blood_group,
        req.requested_units,
        req.priority_level
    )


@app.post("/api/operations/requests/{request_id}/review")
def api_review_request(
    request_id: int,
    req: RequestReviewInput,
    user=Depends(current_user)
):
    if request_id <= 0:
        raise HTTPException(422, "Invalid request ID.")

    if req.decision == "APPROVED" and req.approved_units == 0:
        raise HTTPException(422, "Approved quantity must be positive.")

    if req.decision == "REJECTED" and req.approved_units != 0:
        raise HTTPException(422, "Rejected quantity must be zero.")

    return execute_operation(
        operations.review_blood_request,
        user,
        request_id,
        req.decision,
        req.approved_units
    )


@app.get("/api/operations/orders")
def api_list_orders(user=Depends(current_user)):

    return {
        "rows": execute_operation(
            operations.list_replenishment_orders,
            user
        )
    }


@app.post("/api/operations/orders")
def api_create_order(
    req: ReplenishmentInput,
    user=Depends(current_user)
):
    return execute_operation(
        operations.create_replenishment_order,
        user,
        req.request_id
    )


@app.get("/api/operations/deliveries")
def api_list_deliveries(user=Depends(current_user)):

    return {
        "rows": execute_operation(
            operations.list_deliveries,
            user
        )
    }


@app.post("/api/operations/deliveries")
def api_create_delivery(
    req: DeliveryCreateInput,
    user=Depends(current_user)
):
    return execute_operation(
        operations.create_delivery,
        user,
        req.order_id,
        req.eta_minutes
    )


@app.post("/api/operations/deliveries/{delivery_id}/action")
def api_delivery_action(
    delivery_id: int,
    req: DeliveryActionInput,
    user=Depends(current_user)
):
    if delivery_id <= 0:
        raise HTTPException(422, "Invalid delivery ID.")

    actions = {
        "DISPATCH": operations.dispatch_delivery,
        "COMPLETE": operations.complete_delivery,
        "CANCEL": operations.cancel_delivery
    }

    return execute_operation(
        actions[req.action],
        user,
        delivery_id
    )
