from flask import Flask, render_template, request, jsonify, session, redirect, url_for
from flask_session import Session
import oracledb
import requests
import re
import subprocess
from datetime import datetime, timedelta

app = Flask(__name__)
app.secret_key = 'auca_super_secret_key'
app.config['SESSION_TYPE'] = 'filesystem'
Session(app)

def get_db_connection():
    conn = oracledb.connect(user="lecturer", password="AUCA2025", dsn="localhost:1521/XEPDB1")
    if 'username' in session:
        cursor = conn.cursor()
        try:
            cursor.execute(f"begin dbms_session.set_identifier('{session['username']}'); end;")
        except Exception:
            pass
    return conn

# --- PAGE ROUTES ---

@app.route('/')
def home():
    if 'user_id' in session: return redirect(url_for('dashboard'))
    return redirect(url_for('login'))

@app.route('/login', methods=['GET', 'POST'])
def login():
    if request.method == 'POST':
        full_name, username = request.form.get('full_name'), request.form.get('username')
        try:
            conn = get_db_connection(); cursor = conn.cursor()
            cursor.execute("""
                select u.user_id, u.status, r.role_name 
                from users u 
                join roles r on u.role_id = r.role_id 
                where lower(u.full_name) = lower(:name) and lower(u.username) = lower(:uname)
            """, name=full_name, uname=username)
            
            user = cursor.fetchone(); conn.close()
            if user:
                if user[1] == 'inactive': return render_template('login.html', error="Account is inactive. Access denied.")
                session['user_id'], session['username'], session['role'], session['full_name'] = user[0], username, user[2], full_name
                return redirect(url_for('dashboard'))
            return render_template('login.html', error="Invalid Name or Username.")
        except Exception as e: return render_template('login.html', error=f"DB error: {str(e)}")
    return render_template('login.html')

@app.route('/register', methods=['GET', 'POST'])
def register():
    if request.method == 'POST':
        try:
            conn = get_db_connection(); cursor = conn.cursor()
            cursor.execute("""
                insert into users (username, password_hash, email, role_id, status, full_name) 
                values (:uname, 'nopassword', :email, 1, 'active', :name)
            """, uname=request.form.get('username'), email=request.form.get('email'), name=request.form.get('full_name'))
            conn.commit(); conn.close()
            return render_template('login.html', error="Registration successful! Please login.")
        except Exception as e: return render_template('register.html', error=f"Error: {str(e)}")
    return render_template('register.html')

@app.route('/logout')
def logout():
    session.clear(); return redirect(url_for('login'))

@app.route('/dashboard')
def dashboard():
    if 'user_id' not in session: return redirect(url_for('login'))
    return render_template('index.html', role=session['role'], name=session['full_name'], username=session['username'])

# --- ANALYTICS & CHART API ROUTES ---

@app.route('/api/cities', methods=['GET'])
def get_cities():
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("select city_name from cities order by city_name")
        rows = cursor.fetchall(); conn.close()
        return jsonify([r[0] for r in rows])
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/data_quality', methods=['GET'])
def get_data_quality():
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("select count(*) from air_quality_readings"); accepted = cursor.fetchone()[0]
        cursor.execute("select count(*) from rejected_records"); rejected = cursor.fetchone()[0]
        total = accepted + rejected
        cursor.execute("select rejection_reason, count(*) from rejected_records group by rejection_reason order by count(*) desc")
        reasons = cursor.fetchall()
        conn.close()
        return jsonify({"total": total, "accepted": accepted, "rejected": rejected, "reasons_labels": [r[0] for r in reasons], "reasons_values": [r[1] for r in reasons]})
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/q1', methods=['GET'])
def q1():
    conn = get_db_connection(); cursor = conn.cursor()
    cursor.execute("select * from v_q1_avg_pm25_by_city"); rows = cursor.fetchall(); conn.close()
    return jsonify({"cities": [r[0] for r in rows], "values": [r[1] for r in rows]})

@app.route('/api/q3', methods=['GET'])
def q3():
    city = request.args.get('city', 'beijing')
    conn = get_db_connection(); cursor = conn.cursor()
    cursor.execute("select season, avg_aqi from v_q3_seasonal_trend where city_name = :city", city=city)
    rows = cursor.fetchall(); conn.close()
    return jsonify({r[0]: r[1] for r in rows})

@app.route('/api/new_charts', methods=['GET'])
def new_charts():
    city = request.args.get('city', 'beijing')
    conn = get_db_connection(); cursor = conn.cursor()
    cursor.execute("select hour_of_day, avg_aqi from v_q6_worst_hours where city_name = :city order by hour_of_day", city=city)
    hours = cursor.fetchall(); conn.close()
    return jsonify({"hours_labels": [r[0] for r in hours], "hours_values": [r[1] for r in hours]})

@app.route('/api/pie_chart', methods=['GET'])
def get_pie_chart():
    city = request.args.get('city', 'beijing')
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("""
            select 
                case when a.us_aqi <= 50 then 'Good'
                     when a.us_aqi <= 100 then 'Moderate'
                     when a.us_aqi <= 150 then 'Unhealthy for Sensitive'
                     when a.us_aqi <= 200 then 'Unhealthy'
                     else 'Hazardous' end as category,
                count(*) as total
            from air_quality_readings a join cities c on a.city_id = c.city_id
            where lower(c.city_name) = lower(:city)
            group by case when a.us_aqi <= 50 then 'Good'
                          when a.us_aqi <= 100 then 'Moderate'
                          when a.us_aqi <= 150 then 'Unhealthy for Sensitive'
                          when a.us_aqi <= 200 then 'Unhealthy'
                          else 'Hazardous' end
        """, city=city)
        rows = cursor.fetchall(); conn.close()
        return jsonify({r[0]: r[1] for r in rows})
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/report', methods=['GET'])
def get_report():
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("select start_date, end_date, total_rows, to_char(log_time, 'YYYY-MM-DD HH24:MI') from system_logs order by log_id desc fetch first 1 rows only")
        row = cursor.fetchone(); conn.close()
        if row: return jsonify({"start": row[0], "end": row[1], "rows": row[2], "time": row[3]})
        return jsonify({"message": "No data loaded yet."})
    except Exception as e: return jsonify({"error": str(e)})

# --- ALERTS & PREDICTIONS ---

@app.route('/api/alerts', methods=['GET'])
def get_alerts():
    city = request.args.get('city', 'beijing')
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("""
            select a.alert_id, c.city_name, a.severity, a.message, to_char(a.alert_time, 'YYYY-MM-DD HH24:MI'), a.status
            from alerts a join cities c on a.city_id = c.city_id
            where lower(c.city_name) = lower(:city)
            order by a.alert_time desc
        """, city=city)
        rows = cursor.fetchall(); conn.close()
        return jsonify([{"id": r[0], "city": r[1], "severity": r[2], "message": r[3], "time": r[4], "status": r[5]} for r in rows])
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/alert_action', methods=['POST'])
def alert_action():
    data = request.json
    alert_id, action = data.get('alert_id'), data.get('action')
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        if action == 'delete': cursor.execute("delete from alerts where alert_id = :id", id=alert_id)
        elif action == 'approve': cursor.execute("update alerts set status = 'approved' where alert_id = :id", id=alert_id)
        elif action == 'block': cursor.execute("update alerts set status = 'blocked' where alert_id = :id", id=alert_id)
        conn.commit(); conn.close()
        return jsonify({"result": f"Alert {alert_id} successfully {action}d."})
    except Exception as e: return jsonify({"result": f"Error: {str(e)}"})

@app.route('/api/predictions', methods=['GET'])
def get_predictions():
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("""
            select p.prediction_id, c.city_name, p.predicted_aqi, to_char(p.prediction_date, 'YYYY-MM-DD HH24:MI') 
            from predictions p join cities c on p.city_id = c.city_id
            where p.prediction_date >= sysdate
            order by p.prediction_date asc
            fetch first 10 rows only
        """)
        rows = cursor.fetchall(); conn.close()
        return jsonify([{"id": r[0], "city": r[1], "aqi": r[2], "time": r[3]} for r in rows])
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/prediction_action', methods=['POST'])
def prediction_action():
    data = request.json
    pred_id, action = data.get('prediction_id'), data.get('action')
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        if action == 'delete': cursor.execute("delete from predictions where prediction_id = :id", id=pred_id)
        conn.commit(); conn.close()
        return jsonify({"result": f"Prediction {pred_id} successfully {action}d."})
    except Exception as e: return jsonify({"result": f"Error: {str(e)}"})

# --- ACTIONS (CLEANING, ADMIN) ---

@app.route('/api/clean_data', methods=['POST'])
def clean_data():
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.callproc('security_pkg.check_officer_action', [session['username']])
        
        end_date = datetime.now().strftime('%Y-%m-%d')
        start_date = (datetime.now() - timedelta(days=5*365)).strftime('%Y-%m-%d')
        
        # 1. Download raw data
        subprocess.run(["python", "download_data.py"], check=True)
        
        # 2. Clean and load into database
        cursor.callproc('load_air_quality_data')
        
        # 3. Generate predictions automatically
        cursor.execute("truncate table predictions")
        cursor.callproc('generate_predictions_from_db')
        
        # 4. Generate historical alerts automatically
        cursor.callproc('generate_alerts_from_history')
        
        cursor.execute("select count(*) from air_quality_readings")
        total_rows = cursor.fetchone()[0]
        cursor.execute("insert into system_logs (action_type, start_date, end_date, total_rows) values ('API Download', :s, :e, :r)", s=start_date, e=end_date, r=total_rows)
        
        conn.commit(); conn.close()
        return jsonify({"result": f"Success! Loaded {total_rows} rows, generated predictions, and generated historical alerts."})
    except Exception as e: return jsonify({"result": f"Error: {str(e)}"})

@app.route('/api/admin/users', methods=['GET'])
def admin_get_users():
    if 'role' not in session or session['role'] != 'system_admin': return jsonify({"error": "Access Denied"})
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("select u.user_id, u.full_name, u.username, r.role_name, u.status from users u join roles r on u.role_id = r.role_id order by u.user_id")
        rows = cursor.fetchall(); conn.close()
        return jsonify([{"id": r[0], "name": r[1], "username": r[2], "role": r[3], "status": r[4]} for r in rows])
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/admin/health', methods=['GET'])
def admin_health():
    if 'role' not in session or session['role'] != 'system_admin': return jsonify({"error": "Access Denied"})
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("select count(*) from users where status = 'active'"); active_users = cursor.fetchone()[0]
        cursor.execute("select count(*) from air_quality_readings"); total_readings = cursor.fetchone()[0]
        cursor.execute("select count(*) from alerts"); total_alerts = cursor.fetchone()[0]
        cursor.execute("select count(*) from audit_history"); total_audits = cursor.fetchone()[0]
        conn.close()
        return jsonify({"active_users": active_users, "total_readings": total_readings, "total_alerts": total_alerts, "total_audits": total_audits})
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/admin/add_user', methods=['POST'])
def admin_add_user():
    if 'role' not in session or session['role'] != 'system_admin': return jsonify({"result": "Access Denied"})
    data = request.json
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("""
            insert into users (username, password_hash, email, role_id, status, full_name) 
            values (:uname, 'nopassword', :email, :role, 'active', :name)
        """, uname=data.get('username'), email=data.get('email'), role=data.get('role_id'), name=data.get('full_name'))
        conn.commit(); conn.close()
        return jsonify({"result": f"User {data.get('full_name')} created successfully."})
    except Exception as e: return jsonify({"result": f"Error: {str(e)}"})

@app.route('/api/admin/toggle_user', methods=['POST'])
def admin_toggle_user():
    if 'role' not in session or session['role'] != 'system_admin': return jsonify({"result": "Access Denied"})
    data = request.json
    user_id = data.get('user_id')
    action = data.get('action')
    status = data.get('status')
    
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        if action == 'delete':
            if int(user_id) == int(session['user_id']):
                return jsonify({"result": "You cannot delete your own Admin account."})
            cursor.execute("delete from users where user_id = :id", id=user_id)
            msg = "User deleted permanently."
        else:
            cursor.execute("update users set status = :status where user_id = :id", status=status, id=user_id)
            msg = "User status updated."
            
        conn.commit(); conn.close()
        return jsonify({"result": msg})
    except Exception as e: return jsonify({"result": f"Error: {str(e)}"})

@app.route('/api/admin/audit_log', methods=['GET'])
def get_audit_log():
    if 'role' not in session or session['role'] != 'system_admin': return jsonify({"error": "Access Denied"})
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("""
            select a.audit_id, a.table_name, a.action_type, 
                   nvl(u.full_name, a.changed_by) as changed_by, 
                   to_char(a.change_time, 'YYYY-MM-DD HH24:MI') 
            from audit_history a
            left join users u on lower(u.username) = lower(a.changed_by)
            order by a.audit_id desc fetch first 50 rows only
        """)
        rows = cursor.fetchall(); conn.close()
        return jsonify([{"id": r[0], "table": r[1], "action": r[2], "user": r[3], "time": r[4]} for r in rows])
    except Exception as e: return jsonify({"error": str(e)})

@app.route('/api/admin/ddl_log', methods=['GET'])
def get_ddl_log():
    if 'role' not in session or session['role'] != 'system_admin': return jsonify({"error": "Access Denied"})
    try:
        conn = get_db_connection(); cursor = conn.cursor()
        cursor.execute("""
            select d.log_id as id, nvl(u.full_name, d.username) as username, 
                   d.event_type as event, d.object_name as object, 
                   to_char(d.timestamp, 'YYYY-MM-DD HH24:MI') as time 
            from ddl_log d
            left join users u on lower(u.username) = lower(d.username)
            order by d.log_id desc fetch first 50 rows only
        """)
        rows = cursor.fetchall(); conn.close()
        return jsonify([{"id": r[0], "user": r[1], "event": r[2], "object": r[3], "time": r[4]} for r in rows])
    except Exception as e: return jsonify({"error": str(e)})

# --- AI CHATBOT ---
@app.route('/api/ask-ai', methods=['POST'])
def ask_ai():
    data = request.json
    question = data.get('question')
    sql_prompt = """You are an Oracle SQL expert. Translate the question into a valid SELECT statement.
    Views:
    1. v_city_averages (city_name, average_pm2_5, average_aqi, total_readings)
    2. v_worst_hours (city_name, hour_of_day, average_aqi)
    3. v_active_alerts (alert_id, city_name, severity, message, alert_time)
    Rules:
    - Use EXACT column names.
    - NEVER use LIMIT. Use FETCH FIRST 1 ROWS ONLY instead.
    - When filtering by city name, ALWAYS use: WHERE lower(city_name) = lower('beijing')
    - If the user asks for the "worst" or "highest" city, use: SELECT city_name FROM v_city_averages ORDER BY average_aqi DESC FETCH FIRST 1 ROWS ONLY
    - If the user asks for the "best" or "lowest" city, use: SELECT city_name FROM v_city_averages ORDER BY average_aqi ASC FETCH FIRST 1 ROWS ONLY
    - If the user asks for the "worst time" for a city, use: SELECT hour_of_day FROM v_worst_hours WHERE lower(city_name) = lower('CITY_NAME_HERE') ORDER BY average_aqi DESC FETCH FIRST 1 ROWS ONLY
    - If the question cannot be answered, reply exactly: I DO NOT KNOW
    - Output ONLY the raw SQL query. No markdown, no explanation."""
    
    full_prompt = f"{sql_prompt}\n\nQuestion: {question}\nSQL:"
    
    try:
        ollama_res = requests.post("http://localhost:11434/api/generate", json={"model": "llama3", "prompt": full_prompt, "stream": False})
        raw_response = ollama_res.json()['response'].strip()
        
        if "I DO NOT KNOW" in raw_response.upper(): 
            return jsonify({"answer": "I'm sorry, but I don't have information about that in my database."})
            
        match = re.search(r'(SELECT.*?)(?:;|$)', raw_response, re.IGNORECASE | re.DOTALL)
        if not match: 
            return jsonify({"answer": "I understood your question, but I couldn't figure out how to search the database for it."})
            
        sql_query = match.group(1).strip()
        
        try:
            conn = get_db_connection(); cursor = conn.cursor()
            cursor.execute(sql_query); rows = cursor.fetchall(); conn.close()
        except Exception:
            return jsonify({"answer": "I tried to search the database, but I don't have the exact data you are looking for."})
        
        if not rows: 
            return jsonify({"answer": "I searched the database, but I couldn't find any records matching your question."})
            
        db_result = str(rows[0][0]) if len(rows) == 1 and len(rows[0]) == 1 else " | ".join([str(r[0]) for r in rows[:5]])
        
        explain_prompt = f"""
        The user asked: "{question}"
        My database returned this result: "{db_result}".
        Use these EXACT AQI categories:
        - 0-50: Good
        - 51-100: Moderate
        - 101-150: Unhealthy for Sensitive Groups
        - 151-200: Unhealthy
        - 201-300: Very Unhealthy
        - 301+: Hazardous
        Write a helpful, 2-sentence response.
        """
        
        explanation_res = requests.post("http://localhost:11434/api/generate", json={"model": "llama3", "prompt": explain_prompt, "stream": False})
        return jsonify({"answer": explanation_res.json()['response'].strip()})
        
    except Exception as e: 
        return jsonify({"answer": "I'm having trouble connecting to my brain right now. Please make sure Ollama is running."})

if __name__ == '__main__':
    app.run(debug=True)