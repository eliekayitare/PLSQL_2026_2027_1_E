
from Backend.db import db_cursor, rows_to_dicts


# ==========================================
# DATABASE QUERY HELPER
# ==========================================

def fetch_rows(sql, params=None):
    with db_cursor() as (_, cur):
        cur.execute(sql, params or {})
        return rows_to_dicts(cur)


def fetch_one(sql, params=None):
    rows = fetch_rows(sql, params)
    return rows[0] if rows else {}


# ==========================================
# DASHBOARD OVERVIEW
# ==========================================

def get_dashboard_overview():
    return fetch_one("""
        SELECT
            (SELECT COUNT(*) FROM DONORS)
                AS TOTAL_DONORS,

            (SELECT COUNT(*) FROM FACILITIES)
                AS TOTAL_FACILITIES,

            (SELECT COUNT(*) FROM FACILITIES
             WHERE BLOOD_MONITORING_YN = 'Y')
                AS MONITORED_FACILITIES,

            (SELECT SUM(CURRENT_UNITS)
             FROM VW_SIM_DISTRIBUTION_INVENTORY)
                AS TOTAL_INVENTORY,

            (SELECT COUNT(*)
             FROM VW_SIMULATED_STOCKOUT_RISK
             WHERE STOCKOUT_RISK_FLAG = 'Y')
                AS AT_RISK_RECORDS,

            (SELECT COUNT(*) FROM BLOOD_REQUESTS
             WHERE DATA_SOURCE = 'SIMULATED'
             AND REQUEST_STATUS = 'PENDING')
                AS PENDING_REQUESTS,

            (SELECT COUNT(*) FROM SIM_DELIVERIES
             WHERE DELIVERY_STATUS = 'DELIVERED')
                AS COMPLETED_DELIVERIES,

            (SELECT COUNT(*) FROM BLOOD_DEMAND_HISTORY
             WHERE DATA_SOURCE = 'SIMULATED')
                AS HISTORICAL_DEMAND_RECORDS

        FROM DUAL
    """)


# ==========================================
# DONOR ANALYTICS
# ==========================================

def get_donor_analytics():
    return {
        "summary": fetch_rows("""
            SELECT * FROM VW_DONOR_SUMMARY
        """),

        "blood_groups": fetch_rows("""
            SELECT *
            FROM VW_DONOR_BLOOD_GROUP_STATS
            ORDER BY BLOOD_GROUP
        """)
    }


# ==========================================
# BLOOD INVENTORY
# ==========================================

def get_inventory_analytics():
    return {
        "inventory": fetch_rows("""
            SELECT *
            FROM VW_SIM_DISTRIBUTION_INVENTORY
            ORDER BY FACILITY_NAME, BLOOD_GROUP
        """),

        "by_blood_group": fetch_rows("""
            SELECT BLOOD_GROUP,
                   SUM(CURRENT_UNITS) AS TOTAL_UNITS,
                   SUM(RESERVED_UNITS) AS RESERVED_UNITS,
                   SUM(AVAILABLE_UNITS) AS AVAILABLE_UNITS
            FROM VW_SIM_DISTRIBUTION_INVENTORY
            GROUP BY BLOOD_GROUP
            ORDER BY BLOOD_GROUP
        """),

        "by_province": fetch_rows("""
            SELECT PROVINCE,
                   SUM(CURRENT_UNITS) AS TOTAL_UNITS,
                   SUM(AVAILABLE_UNITS) AS AVAILABLE_UNITS
            FROM VW_SIM_DISTRIBUTION_INVENTORY
            GROUP BY PROVINCE
            ORDER BY PROVINCE
        """),

        "data_source": "SIMULATED"
    }


# ==========================================
# STOCK-OUT RISK MONITORING
# ==========================================

def get_stockout_risk(risk_level=None):
    return fetch_rows("""
        SELECT *
        FROM VW_SIMULATED_STOCKOUT_RISK
        WHERE (:risk IS NULL OR RISK_LEVEL = :risk)
        ORDER BY
            CASE RISK_LEVEL
                WHEN 'STOCK_OUT' THEN 1
                WHEN 'CRITICAL' THEN 2
                WHEN 'HIGH' THEN 3
                WHEN 'MODERATE' THEN 4
                ELSE 5
            END,
            PROJECTED_SHORTFALL DESC
    """, {
        "risk": risk_level.upper() if risk_level else None
    })


def get_risk_summary():
    return fetch_rows("""
        SELECT RISK_LEVEL,
               COUNT(*) AS TOTAL_RECORDS,
               SUM(CLOSING_STOCK) AS TOTAL_STOCK,
               SUM(PREDICTED_DEMAND) AS TOTAL_DEMAND,
               SUM(PROJECTED_SHORTFALL) AS TOTAL_SHORTFALL
        FROM VW_SIMULATED_STOCKOUT_RISK
        GROUP BY RISK_LEVEL
    """)


# ==========================================
# DEMAND FORECASTING
# ==========================================

def get_forecast_analytics():
    return {
        "forecasts": fetch_rows("""
            SELECT *
            FROM VW_SELECTED_DEMAND_FORECAST
            ORDER BY FACILITY_NAME, BLOOD_GROUP
        """),

        "model_accuracy": fetch_rows("""
            SELECT *
            FROM VW_FORECAST_MODEL_ACCURACY
            ORDER BY MAE
        """),

        "period_accuracy": fetch_rows("""
            SELECT *
            FROM VW_FORECAST_PERIOD_ACCURACY
        """),

        "best_model": fetch_one("""
            SELECT *
            FROM VW_BEST_FORECAST_MODEL
        """),

        "stock_coverage": fetch_rows("""
            SELECT *
            FROM VW_BLOOD_STOCK_COVERAGE
            ORDER BY FACILITY_NAME, BLOOD_GROUP
        """),

        "gap_buffer": fetch_rows("""
            SELECT *
            FROM VW_BLOOD_GAP_BUFFER
            ORDER BY PROJECTED_SHORTFALL DESC
        """),

        "data_source": "SIMULATED"
    }


# ==========================================
# EXPIRY AND WASTAGE
# ==========================================

def get_wastage_analytics():
    return {
        "by_blood_group": fetch_rows("""
            SELECT *
            FROM VW_BLOOD_WASTAGE_STATS
            ORDER BY TOTAL_EXPIRED DESC
        """),

        "by_facility": fetch_rows("""
            SELECT *
            FROM VW_FACILITY_WASTAGE_STATS
            ORDER BY TOTAL_EXPIRED DESC
        """),

        "by_province": fetch_rows("""
            SELECT *
            FROM VW_PROVINCE_WASTAGE_STATS
            ORDER BY TOTAL_EXPIRED DESC
        """),

        "monthly": fetch_rows("""
            SELECT *
            FROM VW_MONTHLY_WASTAGE_STATS
            ORDER BY MONTH_DATE
        """),

        "legacy_expiry": fetch_rows("""
            SELECT *
            FROM VW_EXPIRY_MONITORING_SUMMARY
            WHERE DATA_SOURCE = 'LEGACY_UNVERIFIED'
        """)
    }


# ==========================================
# REPLENISHMENT RECOMMENDATIONS
# ==========================================

def get_replenishment_analytics():
    return {
        "recommendations": fetch_rows("""
            SELECT *
            FROM VW_REPLENISHMENT_RECOMMENDATIONS
            ORDER BY RECOMMENDED_UNITS DESC
        """),

        "source_inventory": fetch_rows("""
            SELECT *
            FROM SIM_SOURCE_INVENTORY
            ORDER BY BLOOD_GROUP
        """),

        "data_source": "SIMULATED"
    }


# ==========================================
# DISTRIBUTION AND DELIVERY
# ==========================================

def get_distribution_analytics():
    return {
        "summary": fetch_one("""
            SELECT *
            FROM VW_SIM_DISTRIBUTION_SUMMARY
        """),

        "deliveries": fetch_rows("""
            SELECT *
            FROM VW_SIM_DELIVERY_TRACKING
            ORDER BY DELIVERY_ID DESC
        """),

        "delivery_modes": fetch_rows("""
            SELECT *
            FROM VW_SIM_DELIVERY_MODE_STATS
        """),

        "by_province": fetch_rows("""
            SELECT *
            FROM VW_SIM_PROVINCE_DELIVERIES
        """),

        "data_source": "SIMULATED"
    }


# ==========================================
# GEOGRAPHICAL ANALYTICS
# ==========================================

def get_facility_map(monitored_only=False):
    return fetch_rows("""
        SELECT FACILITY_ID,
               FACILITY_NAME,
               DETAILED_FACILITY_TYPE,
               PROVINCE,
               DISTRICT,
               LATITUDE,
               LONGITUDE,
               BLOOD_MONITORING_YN
        FROM FACILITIES
        WHERE LATITUDE IS NOT NULL
          AND LONGITUDE IS NOT NULL
          AND ACTIVE_YN = 'Y'
          AND (
              :monitored = 0
              OR BLOOD_MONITORING_YN = 'Y'
          )
        ORDER BY FACILITY_NAME
    """, {
        "monitored": int(monitored_only)
    })


# ==========================================
# AUDIT LOGS
# ==========================================

def get_audit_logs():
    return fetch_rows("""
        SELECT AUDIT_ID,
               ENTITY_TYPE,
               ENTITY_ID,
               ACTION_TYPE,
               OLD_VALUE,
               NEW_VALUE,
               PERFORMED_BY,
               EVENT_TIMESTAMP
        FROM INVENTORY_AUDIT_LOG
        ORDER BY AUDIT_ID DESC
        FETCH FIRST 100 ROWS ONLY
    """)
