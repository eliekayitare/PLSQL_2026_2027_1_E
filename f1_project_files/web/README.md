# FIA Circuit Safety Console (Option A website)

A small Flask website over the PL/SQL packages.

| Part | What it does | Database user |
|---|---|---|
| Overview tab | Rankings and tables read from the `v_ai_*` views | `ai_reader` (SELECT on 8 views only) |
| Actions tab | Calls `pkg_ui.<procedure>`; the package checks role, account and rules, and its DBMS_OUTPUT text is shown as the result | `fia_project` |
| Ask your system panel | Same fixed-SELECT logic as `notebooks/ask_system.ipynb`; refuses write requests and unknown topics | `ai_reader` |

## Run

```
pip install -r requirements.txt
python app.py
```

It asks for the `ai_reader` and `fia_project` passwords (typed, never stored). Then open http://127.0.0.1:5000.

## Files

- `app.py` routes, `db.py` Oracle connections and DBMS_OUTPUT capture
- `actions.py` the list of allowed actions (a whitelist) and argument checks
- `ask_engine.py` the question router and answers
- `templates/index.html`, `static/style.css`, `static/app.js` the page
