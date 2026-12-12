import os, json, webbrowser                               # Core imports
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer # Web server
from urllib.parse import urlparse, parse_qs                 # URL parser

try: import oracledb                                        # Optional Oracle driver
except ImportError: oracledb = None

STATE_FILE = "bookstore_live_state.json"                    # Saved state file
DEFAULT_STATE = {                                           # Default bookstore data
    "connected_as": "BOOKSTORE_READER (read-only views/tables)",
    "rules": {
        "CAMPUS_TAX_RATE": {"value": 0.18, "desc": "Campus sales tax rate (18%)"},
        "LOW_STOCK_THRESHOLD": {"value": 10, "desc": "Low-stock alert threshold when stock_qty <= value"},
        "MAX_DISCOUNT_PCT": {"value": 25, "desc": "Maximum allowed discount percentage"},
        "MAX_ORDER_QTY": {"value": 20, "desc": "Maximum quantity per book in a single order"},
    },
    "roles": {"ADMIN": ["MANAGE_RULES", "UPDATE_PRICES", "RESTOCK_BOOKS", "PLACE_ORDER"], "MANAGER": ["UPDATE_PRICES", "RESTOCK_BOOKS", "PLACE_ORDER"], "CLIENT": ["PLACE_ORDER"]},
    "categories": [
        {"category": "Business & Economics", "books": 2153, "units": 68721, "forecast_2027_01": 324.95, "mae": 14.10},
        {"category": "Literature", "books": 2143, "units": 68638, "forecast_2027_01": 321.45, "mae": 15.20},
        {"category": "Computer Science", "books": 2140, "units": 67349, "forecast_2027_01": 321.00, "mae": 12.40},
        {"category": "General Studies", "books": 2137, "units": 68366, "forecast_2027_01": 320.55, "mae": 13.50},
        {"category": "Science & Math", "books": 2127, "units": 68534, "forecast_2027_01": 319.05, "mae": 11.85},
    ],
    "orders": [{"order_id": 1, "customer_id": 3, "payment_method": "MOMO", "status": "COMPLETED", "total_amount": 46.70, "date": "2026-12-10"}],
    "audit_log": [
        {"audit_id": 1, "by": "mgr_claire", "action": "PLACE_ORDER", "target": "ORDERS(#1)", "detail": "stock_qty=52, total=46.7"},
        {"audit_id": 2, "by": "mgr_claire", "action": "RESTOCK_BOOK", "target": "BOOKS(#10001)", "detail": "stock_qty=57 (+5)"},
    ],
}

def db():                                                   # Connect to Oracle if env vars exist
    d, u, p = os.getenv("ORACLE_DSN"), os.getenv("ORACLE_USER"), os.getenv("ORACLE_PASSWORD")
    return (oracledb.connect(user=u, password=p, dsn=d), u, d) if (d and u and p and oracledb) else (None, None, None)

def load_state():                                           # Load JSON state + sync Oracle rules
    s = json.loads(json.dumps(DEFAULT_STATE))
    if os.path.exists(STATE_FILE):
        try: s.update(json.load(open(STATE_FILE, encoding="utf-8")))
        except Exception: pass
    try:
        c, u, d = db()
        if c:
            s["connected_as"] = f"{u.upper()} @ {d} (live Oracle)"
            cur = c.cursor()
            for k, v, desc in cur.execute("SELECT rule_key, rule_value, description FROM business_rules"):
                s["rules"][k] = {"value": float(v), "desc": desc}
            cur.close(); c.close()
    except Exception: pass
    return s

def save_state(s): json.dump(s, open(STATE_FILE, "w", encoding="utf-8"), indent=2) # Save JSON state

def update_rule(s, key, val):                               # Update rule in state, Oracle & audit log
    k, v = key.strip().upper(), float(val)
    if k not in s["rules"]: return f"Unknown rule '{k}'. Available rules: {', '.join(s['rules'].keys())}"
    old = s["rules"][k]["value"]; s["rules"][k]["value"] = v; msg = "saved locally"
    try:
        c, _, _ = db()
        if c:
            cur = c.cursor(); cur.execute("UPDATE business_rules SET rule_value = :v WHERE UPPER(rule_key) = :k", {"v": v, "k": k})
            c.commit(); cur.close(); c.close(); msg = "updated in Oracle BUSINESS_RULES + local state"
    except Exception as e: msg = f"saved locally (Oracle note: {e})"
    s["audit_log"].insert(0, {"audit_id": max([a["audit_id"] for a in s["audit_log"]], default=0) + 1, "by": "instructor_demo", "action": "UPDATE_RULE", "target": f"BUSINESS_RULES({k})", "detail": f"{old} -> {v}"})
    save_state(s); return f"Updated {k}: {old} -> {v} ({msg})."

def ask(q, s):                                              # Handle queries & "set rule <KEY> <VAL>"
    q = (q or "").strip()
    if not q: return "Type a question about the Campus Bookstore system."
    p = q.split()
    if len(p) >= 4 and p[0].lower() == "set" and p[1].lower() == "rule": return update_rule(s, p[2], p[3])
    ql, hits = q.lower(), []
    if any(w in ql for w in ["rule", "tax", "discount", "threshold", "stock limit", "max", "policy"]): hits += [f"{k} = {v['value']} — {v['desc']} (source: business_rules)" for k, v in s["rules"].items()]
    if any(w in ql for w in ["role", "admin", "manager", "client", "permission", "access", "who can"]): hits += [f"Role {r}: {', '.join(perms)} (source: role_permissions)" for r, perms in s["roles"].items()]
    if any(w in ql for w in ["category", "categories", "book", "forecast", "predict", "demand", "mae", "catalog"]): hits += [f"{c['category']}: {c['books']} books, {c['units']} units, 2027-01 forecast = {c['forecast_2027_01']} units, MAE = {c['mae']} (source: books / sales_predictions)" for c in s["categories"]]
    if any(w in ql for w in ["order", "sale", "revenue", "payment", "momo", "total", "paid"]):
        hits.append(f"Completed orders: {len(s['orders'])}, total revenue: {sum(o['total_amount'] for o in s['orders'] if o['status'] == 'COMPLETED'):.2f} (source: orders)")
        hits += [f"Order #{o['order_id']}: {o['payment_method']}, {o['status']}, amount {o['total_amount']:.2f} on {o['date']}" for o in s["orders"][:5]]
    if any(w in ql for w in ["audit", "log", "history", "restock", "change", "who updated"]): hits += [f"Audit #{a['audit_id']} by {a['by']}: {a['action']} on {a['target']} -> {a['detail']} (source: audit_log)" for a in s["audit_log"][:5]]
    return "\n".join(hits) if hits else "I don't have that data. I can only answer from the Campus Bookstore data in this system, such as business rules, roles/permissions, categories, forecasts, orders/revenue, and audit logs."

HTML = """<!DOCTYPE html><html><head><meta charset="utf-8"/><title>Campus Bookstore — Ask Your System</title>
<style>body{font-family:Arial,sans-serif;margin:0;background:#f3f5f8;color:#1f2937}.top{background:#162844;color:#fff;padding:12px 20px;display:flex;justify-content:space-between}.sub{background:#e5e7eb;padding:8px 20px;font-size:13px;color:#374151}.wrap{max-width:900px;margin:20px auto;padding:0 16px}.msg-q{background:#dbeafe;padding:10px 14px;border-radius:10px;margin:10px 0 10px auto;max-width:75%}.msg-a{background:#fff;border:1px solid #d1d5db;padding:12px 14px;border-radius:10px;margin:10px 0;max-width:85%;white-space:pre-line}.bar{display:flex;gap:8px;margin-top:16px}input{flex:1;padding:10px 12px;font-size:15px;border:1px solid #9ca3af;border-radius:6px}button{padding:10px 16px;font-size:15px;background:#162844;color:#fff;border:none;border-radius:6px;cursor:pointer}</style></head>
<body><div class="top"><div><strong>Ask your system</strong> (Campus Bookstore Project)</div><div>Live Demo UI</div></div>
<div class="sub" id="conn"></div><div class="wrap"><div id="chat"></div>
<div class="bar"><input id="q" placeholder="Type a question... (or: set rule MAX_DISCOUNT_PCT 30)"/><button onclick="sendQ()">Ask</button></div></div>
<script>
const esc=s=>s.replace(/</g,'&lt;');
async function loadMeta(){const d=await(await fetch('/api/meta')).json();document.getElementById('conn').textContent='Connected as: '+d.connected_as+' | Rules: '+Object.entries(d.rules).map(([k,v])=>k+'='+v.value).join(', ')}
async function sendQ(){const inp=document.getElementById('q'),t=inp.value.trim();if(!t)return;const chat=document.getElementById('chat');chat.innerHTML+=`<div class="msg-q">${esc(t)}</div>`;inp.value='';const data=await(await fetch('/api/ask?q='+encodeURIComponent(t))).json();chat.innerHTML+=`<div class="msg-a">${esc(data.answer)}</div>`;await loadMeta()}
document.getElementById('q').addEventListener('keydown',e=>{if(e.key==='Enter')sendQ()});loadMeta();
</script></body></html>"""

def run_web_ui(port=5050):                                  # Start server and open browser
    s = load_state()
    class H(BaseHTTPRequestHandler):
        def send_j(self, obj):
            b = json.dumps(obj).encode("utf-8")
            self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers(); self.wfile.write(b)
        def do_GET(self):
            p = urlparse(self.path)
            if p.path == "/api/meta": self.send_j({"connected_as": s["connected_as"], "rules": s["rules"]})
            elif p.path == "/api/ask": self.send_j({"answer": ask(parse_qs(p.query).get("q", [""])[0], s)})
            else:
                b = HTML.encode("utf-8")
                self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8"); self.end_headers(); self.wfile.write(b)
        def log_message(self, *a): return
    url = f"http://127.0.0.1:{port}"
    srv = ThreadingHTTPServer(("127.0.0.1", port), H)
    print(f"Running Ask Your System UI at {url}\nType questions in the browser bar, or type 'exit' here to stop.")
    try: webbrowser.open(url)
    except Exception: pass
    try: srv.serve_forever()
    except KeyboardInterrupt: pass
    finally: srv.server_close()

if __name__ == "__main__": run_web_ui()                    # Entry point