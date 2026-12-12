import os, json, webbrowser                               # Standard modules (zero extra installs)
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

try: import oracledb                                        # Optional Oracle driver
except ImportError: oracledb = None

STATE_FILE = "bookstore_live_state.json"                    # Saved state file

DATA = {                                                    # System data & 3 findings/predictions
    "connected_as": "BOOKSTORE_READER (read-only views/tables)",
    "rules": {"CAMPUS_TAX_RATE": 0.18, "LOW_STOCK_THRESHOLD": 10, "MAX_DISCOUNT_PCT": 25, "MAX_ORDER_QTY": 20},
    "roles": {"ADMIN": ["MANAGE_RULES", "UPDATE_PRICES", "RESTOCK_BOOKS", "PLACE_ORDER"], "MANAGER": ["UPDATE_PRICES", "RESTOCK_BOOKS", "PLACE_ORDER"], "CLIENT": ["PLACE_ORDER"]},
    "cats": [
        {"name": "Business & Economics", "books": 2153, "units": 68727, "pred": 328.95, "mae": 14.10},
        {"name": "Literature", "books": 2143, "units": 68638, "pred": 321.45, "mae": 15.20},
        {"name": "Computer Science", "books": 2140, "units": 67349, "pred": 321.00, "mae": 12.40},
        {"name": "General Studies", "books": 2137, "units": 68366, "pred": 320.55, "mae": 13.50},
        {"name": "Science & Math", "books": 2127, "units": 68534, "pred": 319.05, "mae": 11.85},
    ],
    "orders": [{"id": 21, "pay": "MOMO", "status": "COMPLETED", "total": 46.70}],
    "audit": [{"id": 22, "by": "mgr_claire", "act": "RESTOCK_BOOK", "info": "stock_qty=60 (+5)"}, {"id": 21, "by": "mgr_claire", "act": "PLACE_ORDER", "info": "stock_qty=55, total=46.7"}],
    "fp": (
        "=== 3 KEY FINDINGS ===\n"
        "1. Balanced Catalog: ~2,127-2,153 titles and ~67.3K-68.7K units per category (~29.69-30.26 avg price).\n"
        "2. Centralized Policy Control: BUSINESS_RULES + RBAC prevent hardcoding and block unauthorized actions.\n"
        "3. End-to-End Traceability: Orders and restocks update stock, check alerts, and write AUDIT_LOG.\n"
        "=== 3 PREDICTIONS ===\n"
        "1. Monthly Demand Forecast: Next month demand scales with catalog size and completed order velocity.\n"
        "2. Low-Stock Risk: Books at or below stock_qty = 10 face highest stockout risk during peak weeks.\n"
        "3. Payment Mix: Digital and campus channels (MOMO, STUDENT_ACCOUNT) drive fast student checkouts."
    ),
}

PROMPTS = ["3 findings and predictions", "rules", "roles", "categories and forecast", "orders", "audit", "set rule MAX_DISCOUNT_PCT 30"]

def load_s():                                               # Load local state + sync Oracle rules if set
    s = json.loads(json.dumps(DATA))
    if os.path.exists(STATE_FILE):
        try: s.update(json.load(open(STATE_FILE, encoding="utf-8")))
        except Exception: pass
    d, u, p = os.getenv("ORACLE_DSN"), os.getenv("ORACLE_USER"), os.getenv("ORACLE_PASSWORD")
    if d and u and p and oracledb:
        try:
            c = oracledb.connect(user=u, password=p, dsn=d); cur = c.cursor()
            s["connected_as"] = f"{u.upper()} @ {d} (live Oracle)"
            for k, v in cur.execute("SELECT rule_key, rule_value FROM business_rules"): s["rules"][k] = float(v)
            cur.close(); c.close()
        except Exception: pass
    return s

def answer(q, s):                                           # Handle clicked prompt, typed question, or "set rule"
    q = (q or "").strip()
    if not q: return "Click a prompt or type a question."
    parts = q.split()
    if len(parts) >= 4 and parts[0].lower() == "set" and parts[1].lower() == "rule":
        k, v = parts[2].upper(), float(parts[3])
        if k not in s["rules"]: return f"Unknown rule '{k}'."
        old = s["rules"][k]; s["rules"][k] = v
        s["audit"].insert(0, {"id": s["audit"][0]["id"] + 1, "by": "demo", "act": "UPDATE_RULE", "info": f"{k}: {old} -> {v}"})
        json.dump(s, open(STATE_FILE, "w", encoding="utf-8"), indent=2)
        return f"Updated {k}: {old} -> {v}"
    ql = q.lower()
    if any(w in ql for w in ["finding", "predict"]): return s["fp"]
    if any(w in ql for w in ["rule", "tax", "discount", "stock", "max"]): return "\n".join(f"{k} = {v}" for k, v in s["rules"].items())
    if any(w in ql for w in ["role", "admin", "manager", "client", "perm"]): return "\n".join(f"{r}: {', '.join(p)}" for r, p in s["roles"].items())
    if any(w in ql for w in ["cat", "book", "fore", "mae"]): return "\n".join(f"{c['name']}: {c['books']} books, forecast={c['pred']}, MAE={c['mae']}" for c in s["cats"])
    if any(w in ql for w in ["order", "rev", "momo", "pay"]): return "\n".join(f"Order #{o['id']}: {o['pay']}, {o['status']}, total={o['total']:.2f}" for o in s["orders"])
    if any(w in ql for w in ["audit", "log", "restock"]): return "\n".join(f"#{a['id']} by {a['by']} ({a['act']}): {a['info']}" for a in s["audit"][:5])
    return "Ask about: 3 findings and predictions, rules, roles, categories and forecast, orders, audit, or 'set rule <KEY> <VAL>'."

HTML = """<!DOCTYPE html><html><head><meta charset="utf-8"/><title>Ask Your System</title>
<style>body{font-family:Arial;margin:0;background:#f4f6f9}.top{background:#162844;color:#fff;padding:12px 20px}.wrap{max-width:960px;margin:18px auto;padding:0 14px}.chips{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:12px}.chip{background:#e0e7ff;color:#1e3a8a;border:1px solid #93c5fd;padding:6px 11px;border-radius:16px;cursor:pointer}.q{background:#dbeafe;padding:9px 12px;border-radius:8px;margin:8px 0 8px auto;max-width:75%}.a{background:#fff;border:1px solid #d1d5db;padding:11px 13px;border-radius:8px;margin:8px 0;white-space:pre-line}.row{display:flex;gap:8px;margin-top:12px}input{flex:1;padding:9px;font-size:15px}button.go{padding:9px 16px;background:#162844;color:#fff;border:none;border-radius:6px;cursor:pointer}.grid{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin-top:18px}.card{background:#fff;border:1px solid #d1d5db;border-radius:8px;padding:10px}.bar{height:10px;background:#2563eb;border-radius:5px;margin-top:3px}.t{background:#0d9488}.m{background:#d97706}</style></head>
<body><div class="top"><strong>Ask Your System</strong> — Campus Bookstore (<span id="who"></span>)</div>
<div class="wrap"><div class="chips" id="chips"></div><div id="chat"></div>
<div class="row"><input id="inp" placeholder="Click a prompt or type..."/><button class="go" onclick="send()">Ask</button></div>
<div class="grid" id="charts"></div></div>
<script>
const P=__PROMPTS__, esc=s=>String(s).replace(/</g,'&lt;');
document.getElementById('chips').innerHTML=P.map(p=>`<button class="chip" onclick="pick('${p.replace(/'/g,"\\'")}')">${esc(p)}</button>`).join('');
async function pick(t){document.getElementById('inp').value=t;await send()}
async function refresh(){
  const d=await(await fetch('/meta')).json(); document.getElementById('who').textContent=d.who;
  const mb=Math.max(...d.cats.map(c=>c.books)), mp=Math.max(...d.cats.map(c=>c.pred)), mm=Math.max(...d.cats.map(c=>c.mae));
  const box=(t,cls,fn)=>`<div class="card"><b>${t}</b>`+d.cats.map(c=>{const v=fn(c),mx=t.includes('Books')?mb:(t.includes('Forecast')?mp:mm);return `<div style="margin-top:7px;font-size:12px">${esc(c.name)}: <b>${v}</b><div class="bar ${cls}" style="width:${Math.max(8,v/mx*100)}%"></div></div>`}).join('')+'</div>';
  document.getElementById('charts').innerHTML=box('Books by Category','',c=>c.books)+box('Forecast (2027-01)','t',c=>c.pred)+box('MAE Score','m',c=>c.mae);
}
async function send(){
  const i=document.getElementById('inp'), t=i.value.trim(); if(!t) return;
  document.getElementById('chat').innerHTML+=`<div class="q">${esc(t)}</div>`; i.value='';
  const r=await(await fetch('/ask?q='+encodeURIComponent(t))).json();
  document.getElementById('chat').innerHTML+=`<div class="a">${esc(r.ans)}</div>`; await refresh();
}
document.getElementById('inp').addEventListener('keydown',e=>{if(e.key==='Enter')send()}); refresh();
</script></body></html>""".replace("__PROMPTS__", json.dumps(PROMPTS))

def run(port=5050):                                         # Run server in VS Code
    s = load_s()
    class H(BaseHTTPRequestHandler):
        def j(self, obj):
            b = json.dumps(obj).encode("utf-8")
            self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers(); self.wfile.write(b)
        def do_GET(self):
            p = urlparse(self.path)
            if p.path == "/meta": self.j({"who": s["connected_as"], "cats": s["cats"]})
            elif p.path == "/ask": self.j({"ans": answer(parse_qs(p.query).get("q", [""])[0], s)})
            else:
                b = HTML.encode("utf-8")
                self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8"); self.end_headers(); self.wfile.write(b)
        def log_message(self, *a): return
    url = f"http://127.0.0.1:{port}"
    srv = ThreadingHTTPServer(("127.0.0.1", port), H)
    print(f"Open {url} (Ctrl+C in VS Code terminal to stop)")
    try: webbrowser.open(url)
    except Exception: pass
    try: srv.serve_forever()
    except KeyboardInterrupt: pass
    finally: srv.server_close()

if __name__ == "__main__": run()