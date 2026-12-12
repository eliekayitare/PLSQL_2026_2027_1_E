ALL = "every role"
TEAM = "team safety officer, FIA admin"
INSP = "track inspector, FIA admin"
ADMIN = "FIA admin"

SEVERITY = ["LOW", "MEDIUM", "HIGH"]
CATEGORY = ["ENGINE", "GEARBOX", "BRAKES", "SUSPENSION", "OTHER"]


def n(name, label, default=None):
    return {"name": name, "label": label, "type": "number", "default": default}


def t(name, label):
    return {"name": name, "label": label, "type": "text"}


def s(name, label, options):
    return {"name": name, "label": label, "type": "select", "options": options}


ACTIONS = [
    {"id": "register_entry", "group": "Race entries", "label": "Register a race entry", "who": TEAM,
     "fields": [n("race_id", "Race id"), n("driver_id", "Driver id"), n("constructor_id", "Constructor id"),
                n("position_order", "Finishing position"), n("laps_completed", "Laps completed"),
                n("status_id", "Status id")]},
    {"id": "log_pit_stop", "group": "Race entries", "label": "Log a pit stop", "who": TEAM,
     "fields": [n("race_id", "Race id"), n("driver_id", "Driver id"), n("lap", "Lap")]},
    {"id": "report_breakdown", "group": "Race entries", "label": "Report a breakdown", "who": TEAM,
     "fields": [n("race_id", "Race id"), n("driver_id", "Driver id"), s("category", "Category", CATEGORY),
                s("severity", "Severity", SEVERITY), t("description", "Description")]},
    {"id": "inspect_circuit", "group": "Circuits", "label": "Log a circuit inspection", "who": INSP,
     "fields": [n("circuit_id", "Circuit id"), s("severity", "Severity", SEVERITY), t("description", "Description")]},
    {"id": "flag_circuit", "group": "Circuits", "label": "Flag a circuit as high risk", "who": INSP,
     "fields": [n("circuit_id", "Circuit id")]},
    {"id": "approve_circuit", "group": "Circuits", "label": "Approve a circuit", "who": ADMIN,
     "fields": [n("circuit_id", "Circuit id")]},
    {"id": "suspend_circuit", "group": "Circuits", "label": "Suspend a circuit", "who": ADMIN,
     "fields": [n("circuit_id", "Circuit id"), t("reason", "Reason")]},
    {"id": "set_season_lock", "group": "Administration", "label": "Lock or unlock a season", "who": ADMIN,
     "fields": [n("year", "Season year"), s("lock", "Lock", ["Y", "N"])]},
    {"id": "override_result", "group": "Administration", "label": "Override a race result", "who": ADMIN,
     "fields": [n("result_id", "Result id"), n("status_id", "New status id"), t("note", "Note")]},
    {"id": "set_user_status", "group": "Administration", "label": "Activate or deactivate a user", "who": ADMIN,
     "fields": [t("target", "Username"), s("status", "Status", ["ACTIVE", "INACTIVE"])]},
    {"id": "show_circuit_risk", "group": "Reports", "label": "Circuit risk report", "who": ALL,
     "fields": [n("top", "Rows to show", 10)]},
    {"id": "show_constructor_reliability", "group": "Reports", "label": "Constructor reliability report", "who": TEAM,
     "fields": [n("top", "Rows to show", 10)]},
    {"id": "show_warnings", "group": "Reports", "label": "Failure warnings", "who": TEAM,
     "fields": [n("year", "Season", 2023)]},
    {"id": "show_history", "group": "Reports", "label": "Change history", "who": ADMIN,
     "fields": [n("top", "Rows to show", 10)]},
    {"id": "show_load_report", "group": "Reports", "label": "Data load report", "who": ALL, "fields": []},
]

BY_ID = {a["id"]: a for a in ACTIONS}


def build_args(action, username, values):
    args = [username]
    for field in action["fields"]:
        raw = values.get(field["name"])
        if raw is None or str(raw).strip() == "":
            args.append(field.get("default"))
        elif field["type"] == "number":
            try:
                number = float(raw)
            except ValueError:
                raise ValueError(field["label"] + " must be a number.")
            args.append(int(number) if number == int(number) else number)
        elif field["type"] == "select":
            if str(raw) not in field["options"]:
                raise ValueError(field["label"] + " must be one of: " + ", ".join(field["options"]) + ".")
            args.append(str(raw))
        else:
            args.append(str(raw))
    return args
