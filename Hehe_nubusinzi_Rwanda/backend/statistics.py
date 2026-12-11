"""Read-only statistical retrieval using the approved Oracle views."""

from flask import request

from database import main_connection


def _number(value, name, minimum=None, maximum=None):
    if value is None or value == "":
        return None
    try:
        result = int(value)
    except (TypeError, ValueError):
        raise ValueError(f"{name} must be a whole number.")
    if minimum is not None and result < minimum or maximum is not None and result > maximum:
        raise ValueError(f"{name} is outside the allowed range.")
    return result


def _scope(user, district_column="district_id"):
    if user["role"] == "OFFICER":
        return f" AND {district_column} = :scope_district", {"scope_district": user["district_id"]}
    return "", {}


def get_districts(user):
    search = request.args.get("search", "").strip()
    province = request.args.get("province", "").strip()
    if len(search) > 50 or len(province) > 50:
        raise ValueError("Search filters are too long.")
    scope, binds = _scope(user, "s.district_id")
    clauses = ["1 = 1"]
    if search:
        clauses.append("LOWER(d.district_name) LIKE :search")
        binds["search"] = f"%{search.lower()}%"
    if province:
        clauses.append("LOWER(p.province_name) = :province")
        binds["province"] = province.lower()
    cursor = user["_connection"].cursor()
    cursor.execute(f"""
        SELECT s.district_id, d.district_name, p.province_name, s.sample_size,
               s.sample_percent
        FROM vw_rw_district_stats s
        JOIN districts d ON d.district_id = s.district_id
        JOIN provinces p ON p.province_id = d.province_id
        WHERE {' AND '.join(clauses)} {scope}
        ORDER BY s.sample_percent DESC, d.district_name
    """, binds)
    rows = [{"district_id": r[0], "district_name": r[1], "province_name": r[2],
             "sample_size": r[3], "sample_percent": float(r[4])} for r in cursor.fetchall()]
    return {"rows": rows, "threshold_type": "demonstration", "threshold_percent": 30.0,
            "label": "Unweighted sample percentage; not an official population prevalence estimate."}


def get_demographics(user):
    if user["role"] == "OFFICER":
        raise PermissionError
    cursor = user["_connection"].cursor()
    cursor.execute("SELECT age_group, sample_size, drinkers, sample_percent FROM vw_rw_age_stats ORDER BY age_group")
    age = [{"group": r[0], "sample_size": r[1], "drinkers": r[2], "sample_percent": float(r[3])} for r in cursor.fetchall()]
    cursor.execute("SELECT district_id, district_name, gender, sample_size, drinkers, sample_percent, weighted_percent FROM vw_rw_gender_stats ORDER BY district_name, gender")
    gender = [{"district_id": r[0], "district_name": r[1], "gender": r[2], "sample_size": r[3], "drinkers": r[4], "sample_percent": float(r[5]), "weighted_percent": float(r[6])} for r in cursor.fetchall()]
    cursor.execute("SELECT residence_type, sample_size, drinkers, sample_percent FROM vw_rw_residence_stats ORDER BY residence_type")
    residence = [{"residence": r[0], "sample_size": r[1], "drinkers": r[2], "sample_percent": float(r[3])} for r in cursor.fetchall()]
    cursor.execute("SELECT gender, group_type, group_name, sample_size, drinkers, weighted_percent FROM vw_rw_weighted_stats ORDER BY group_type, group_name, gender")
    weighted = [{"gender": r[0], "group_type": r[1], "group_name": r[2], "sample_size": r[3], "drinkers": r[4], "weighted_percent": float(r[5])} for r in cursor.fetchall()]
    return {"age": age, "gender": gender, "residence": residence, "weighted": weighted,
            "note": "Weights are calculated separately for female and male respondents; values are national survey estimates."}


def get_history(user):
    first = _number(request.args.get("from"), "from", 1900, 2100)
    last = _number(request.args.get("to"), "to", 1900, 2100)
    if first and last and first > last:
        raise ValueError("from must not be greater than to.")
    cursor = user["_connection"].cursor()
    clauses, binds = [], {}
    if first is not None: clauses.append("observation_year >= :first"); binds["first"] = first
    if last is not None: clauses.append("observation_year <= :last"); binds["last"] = last
    where = f"WHERE {' AND '.join(clauses)}" if clauses else ""
    cursor.execute(f"SELECT observation_year, consumption_value FROM vw_rw_history_stats {where} ORDER BY observation_year", binds)
    rows = [{"year": r[0], "value": float(r[1]), "unit": "litres per capita"} for r in cursor.fetchall()]
    return {"rows": rows, "source": "WHO historical observations", "available_years": {"from": 2000, "to": 2024},
            "note": "Historical consumption measurements are distinct from NISR survey percentages."}


def get_predictions(user):
    cursor = user["_connection"].cursor()
    cursor.execute("SELECT forecast_year, model_name, predicted_value, mae, rmse, is_selected FROM vw_rw_ai_forecasts ORDER BY model_name")
    models = [{"year": r[0], "model": r[1], "predicted_value": float(r[2]), "mae": float(r[3]), "rmse": float(r[4]), "selected": r[5] == "Y"} for r in cursor.fetchall()]
    cursor.execute("SELECT observation_year, consumption_value FROM vw_rw_history_stats ORDER BY observation_year")
    history = [{"year": r[0], "value": float(r[1]), "kind": "observed"} for r in cursor.fetchall()]
    return {"models": models, "history": history, "note": "The 2025 value is an estimate beyond the 2000-2024 observed dataset, not a confirmed observation."}
