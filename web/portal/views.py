# =============================================================
# views.py
# One function per page. Each one asks Oracle (oracle.py),
# then fills an HTML template. Every rule is checked in Oracle:
# if it says no, its message is shown in red at the top.
# =============================================================

from functools import wraps

from django.contrib import messages
from django.http import JsonResponse
from django.shortcuts import redirect, render
from django.views.decorators.http import require_POST

from . import oracle

SCOPES = ["All crops", "Without paddy rice"]
COLOURS = ["#1f7a72", "#2fa39a", "#7fd1c7", "#bfe8e2", "#dfe9e7"]

# Menu: (page name, label, icon) for each role
MENU = {
    "FARMER": [("dashboard", "Dashboard", "grid"), ("add_harvest", "Add harvest", "plus"),
               ("records", "My records", "list"), ("ask", "Ask", "chat")],
    "OFFICER": [("dashboard", "Dashboard", "grid"), ("records", "Records", "list"),
                ("survey", "Survey data", "table"), ("alerts", "Alerts", "bell"),
                ("reports", "Reports", "chart"), ("ask", "Ask", "chat")],
    "ADMIN": [("dashboard", "Dashboard", "grid"), ("records", "Records", "list"),
              ("survey", "Survey data", "table"), ("alerts", "Alerts", "bell"),
              ("reports", "Reports", "chart"), ("reference", "Reference data", "tag"),
              ("users", "Users", "users"), ("ask", "Ask", "chat")],
}

# Simple line icons (SVG paths), drawn by base.html
ICONS = {
    "grid": '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" '
            'width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" '
            'rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
    "plus": '<circle cx="12" cy="12" r="9"/><path d="M12 8v8M8 12h8"/>',
    "list": '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>',
    "table": '<rect x="3" y="4" width="18" height="16" rx="2"/>'
             '<path d="M3 10h18M9 4v16"/>',
    "bell": '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/>'
            '<path d="M10 21a2 2 0 0 0 4 0"/>',
    "chart": '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
    "tag": '<path d="M20 12l-8 8-9-9V3h8z"/><circle cx="7.5" cy="7.5" r="1.5"/>',
    "users": '<circle cx="9" cy="8" r="4"/><path d="M2 21a7 7 0 0 1 14 0"/>'
             '<path d="M16 3.5a4 4 0 0 1 0 9M22 21a7 7 0 0 0-4-6.3"/>',
    "chat": '<path d="M21 12a8 8 0 0 1-11.8 7L3 21l2-6.2A8 8 0 1 1 21 12z"/>',
    "logout": '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
}


# ---- Helpers ------------------------------------------------------
def kg(value):
    return f"{value:,.0f} kg"


def number(text):
    """A typed number, or None when the box was left empty."""
    text = (text or "").strip()
    return float(text) if text else None


def logged_in(*roles):
    """Only logged-in users with one of these roles may open the page."""
    def decorator(view):
        @wraps(view)
        def wrapper(request, *args, **kwargs):
            user = request.session.get("user")
            if user is None:
                return redirect("login")
            if roles and user["role"] not in roles:
                return redirect("dashboard")
            return view(request, user, *args, **kwargs)
        return wrapper
    return decorator


def page(request, user, template, active, context=None):
    """Draw a page with the sidebar menu and the top bar."""
    menu = [(name, label, ICONS[icon], name == active)
            for name, label, icon in MENU[user["role"]]]
    data = {"user": user, "menu": menu, "logout_icon": ICONS["logout"]}
    data.update(context or {})
    return render(request, "portal/" + template, data)


def scope_from(request):
    scope = request.GET.get("scope", SCOPES[0])
    return scope if scope in SCOPES else SCOPES[0]


# ---- Log in / out --------------------------------------------------
def login_view(request):
    if request.method == "POST":
        username = request.POST.get("username", "").strip().lower()
        try:
            user_id, role = oracle.login(username, request.POST.get("password", ""))
            request.session["user"] = {"user_id": user_id, "username": username,
                                       "role": role}
            return redirect("dashboard")
        except Exception as error:
            messages.error(request, oracle.message(error))
    return render(request, "portal/login.html")


def logout_view(request):
    request.session.flush()
    return redirect("login")


# ---- Dashboard -----------------------------------------------------
@logged_in()
def dashboard(request, user):
    scope = scope_from(request)
    try:
        overview = oracle.summary(user["username"], "v_ai_overview", scope).iloc[0]
        stages = oracle.summary(user["username"], "v_ai_stage", scope)
        categories = oracle.summary(user["username"], "v_ai_category", scope)
        crops = oracle.summary(user["username"], "v_ai_crop", scope)
    except Exception as error:
        messages.error(request, oracle.message(error))
        return page(request, user, "dashboard.html", "dashboard",
                    {"scopes": SCOPES, "scope": scope, "failed": True})

    # Four cards, all numbers read from the views
    counted = stages[stages["in_total_loss"] == "Yes"]
    top_stage = counted.sort_values("loss_kg", ascending=False).iloc[0]
    cards = [
        ("kg", "#8a6a2f", "Total loss", kg(overview["total_loss_kg"]),
         "Season B 2024"),
        ("%", "#2f5f8a", "Share of harvest lost", f"{overview['loss_pct_of_harvest']}%",
         f"of {kg(overview['total_harvest_kg'])} harvested"),
        ("#", "#8a3f8a", "Records reporting a loss", f"{overview['records_with_loss']:,}",
         f"{overview['pct_records_with_loss']}% of {overview['records']:,} records"),
        ("!", "#4a3f8a", "Biggest post-harvest stage", top_stage["stage"],
         kg(top_stage["loss_kg"]) + " lost"),
    ]

    # Bar chart: each bar's length is its share of the biggest one
    stages = stages.sort_values("loss_kg", ascending=False)
    biggest = stages["loss_kg"].max() or 1
    bars = [(row.stage, kg(row.loss_kg), round(row.loss_kg / biggest * 100, 1),
             row.in_total_loss == "No") for row in stages.itertuples()]

    # Donut: top 4 categories + others, drawn with a CSS conic-gradient
    top = categories.sort_values("loss_kg", ascending=False)
    parts = list(zip(top["category_name"].head(4), top["loss_kg"].head(4)))
    others = top["loss_kg"].iloc[4:].sum()
    if others > 0:
        parts.append(("Others", others))
    total = sum(value for name, value in parts) or 1
    slices, legend, start = [], [], 0.0
    for (name, value), colour in zip(parts, COLOURS):
        end = start + value / total * 100
        slices.append(f"{colour} {start:.2f}% {end:.2f}%")
        legend.append((name, colour, f"{value / total * 100:.0f}%"))
        start = end
    donut = "conic-gradient(" + ", ".join(slices) + ")"

    top_crops = crops.sort_values("loss_kg", ascending=False).head(10)
    crop_rows = [(row.crop_name, kg(row.loss_kg), f"{row.loss_pct_of_harvest}%",
                  f"{row.share_pct}%") for row in top_crops.itertuples()]

    return page(request, user, "dashboard.html", "dashboard", {
        "scopes": SCOPES, "scope": scope, "cards": cards, "bars": bars,
        "donut": donut, "legend": legend, "crop_rows": crop_rows})


# ---- Farmer: add a harvest -----------------------------------------
@logged_in("FARMER")
def add_harvest(request, user):
    result = None
    if request.method == "POST":
        form = request.POST
        try:
            record_id, estimate, method = oracle.add_harvest(
                user, int(form["district"]), int(form["crop"]),
                int(form.get("plot_no") or 1), number(form.get("area")),
                number(form.get("harvest")), number(form.get("loss")))
            result = {"record_id": record_id, "estimate": estimate, "method": method}
            messages.success(request, f"Harvest saved (record {record_id}).")
        except ValueError:
            messages.error(request, "Please type numbers only.")
        except Exception as error:
            messages.error(request, oracle.message(error))   # e.g. ORA-20006
    return page(request, user, "add_harvest.html", "add_harvest", {
        "districts": oracle.choices(user["username"], "districts",
                                    "district_id", "district_name"),
        "crops": oracle.choices(user["username"], "crops", "crop_id", "crop_name"),
        "result": result, "form": request.POST})


# ---- Records typed in the app (+ advice notes) ----------------------
@logged_in()
def records(request, user):
    if request.method == "POST" and user["role"] == "OFFICER":
        try:
            oracle.run(user, "pkg_records.add_note",
                       [int(request.POST["record"]), request.POST.get("note", "")],
                       out_id=True)
            messages.success(request, "Advice added.")
        except Exception as error:
            messages.error(request, oracle.message(error))
        return redirect("records")
    try:
        table = oracle.report(user, "records_list")
        notes = oracle.report(user, "notes_list")
    except Exception as error:
        messages.error(request, oracle.message(error))
        return page(request, user, "records.html", "records", {"failed": True})

    # Filters (crop, district) chosen in the page
    crop = request.GET.get("crop", "")
    district = request.GET.get("district", "")
    crop_list = sorted(table["crop_name"].unique()) if len(table) else []
    district_list = sorted(table["district_name"].unique()) if len(table) else []
    if crop:
        table = table[table["crop_name"] == crop]
    if district:
        table = table[table["district_name"] == district]
    titles, body = oracle.rows(table)
    note_titles, note_body = oracle.rows(notes)
    return page(request, user, "records.html", "records", {
        "titles": titles, "body": body, "note_titles": note_titles,
        "note_body": note_body, "crop": crop, "district": district,
        "crop_list": crop_list, "district_list": district_list,
        "record_ids": list(table["record_id"]) if len(table) else []})


# ---- Survey records with filters -----------------------------------
@logged_in("OFFICER", "ADMIN")
def survey(request, user):
    crop = request.GET.get("crop", "")
    district = request.GET.get("district", "")
    titles, body = [], []
    try:
        table = oracle.report(user, "survey_records",
                              int(crop) if crop else None,
                              int(district) if district else None)
        titles, body = oracle.rows(table)
    except Exception as error:
        messages.error(request, oracle.message(error))
    return page(request, user, "survey.html", "survey", {
        "titles": titles, "body": body, "crop": crop, "district": district,
        "crops": oracle.choices(user["username"], "crops", "crop_id", "crop_name"),
        "districts": oracle.choices(user["username"], "districts",
                                    "district_id", "district_name")})


# ---- Loss alerts ----------------------------------------------------
@logged_in("OFFICER", "ADMIN")
def alerts(request, user):
    if request.method == "POST":
        try:
            oracle.run(user, "pkg_records.close_alert", [int(request.POST["alert"])])
            messages.success(request, "Alert closed.")
        except Exception as error:
            messages.error(request, oracle.message(error))
        return redirect("alerts")
    titles, body = [], []
    try:
        titles, body = oracle.rows(oracle.report(user, "open_alerts"))
    except Exception as error:
        messages.error(request, oracle.message(error))
    return page(request, user, "alerts.html", "alerts",
                {"titles": titles, "body": body})


# ---- Reports --------------------------------------------------------
@logged_in("OFFICER", "ADMIN")
def reports(request, user):
    scope = scope_from(request)
    titles, body, bars = [], [], []
    try:
        table = oracle.report(user, "district_report", scope)
        biggest = table["loss_kg"].max() or 1
        bars = [(row.district_name, kg(row.loss_kg),
                 round(row.loss_kg / biggest * 100, 1), False)
                for row in table.head(10).itertuples()]
        titles, body = oracle.rows(table)
    except Exception as error:
        messages.error(request, oracle.message(error))
    return page(request, user, "reports.html", "reports", {
        "scopes": SCOPES, "scope": scope, "bars": bars,
        "titles": titles, "body": body})


# ---- Admin: reference data and users ---------------------------------
@logged_in("ADMIN")
def reference(request, user):
    if request.method == "POST":
        try:
            oracle.run(user, "pkg_records.add_crop",
                       [request.POST.get("name", ""), int(request.POST["category"])],
                       out_id=True)
            messages.success(request, "Crop added.")
        except Exception as error:
            messages.error(request, oracle.message(error))
        return redirect("reference")
    return page(request, user, "reference.html", "reference", {
        "categories": oracle.choices(user["username"], "crop_categories",
                                     "category_id", "category_name"),
        "crops": oracle.choices(user["username"], "crops", "crop_id", "crop_name")})


@logged_in("ADMIN")
def users(request, user):
    if request.method == "POST":
        form = request.POST
        try:
            if form.get("action") == "create":
                oracle.run(user, "pkg_users.create_user",
                           [form.get("username", ""), form.get("password", ""),
                            form.get("role", "")], out_id=True)
                messages.success(request, "User created.")
            else:
                oracle.run(user, "pkg_users.set_status",
                           [int(form["user_id"]), form.get("status", "")])
                messages.success(request, "Status saved.")
        except Exception as error:
            messages.error(request, oracle.message(error))
        return redirect("users")
    titles, body = [], []
    try:
        titles, body = oracle.rows(oracle.report(user, "users_list"))
    except Exception as error:
        messages.error(request, oracle.message(error))
    return page(request, user, "users.html", "users",
                {"titles": titles, "body": body})


# ---- Ask the system (the chatbot) ------------------------------------
@logged_in()
def ask_page(request, user):
    return page(request, user, "ask.html", "ask")


@logged_in()
@require_POST
def ask_answer(request, user):
    """Called by app.js: question in, answer out (JSON)."""
    question = request.POST.get("question", "")
    return JsonResponse({"answer": oracle.ask(question)})
