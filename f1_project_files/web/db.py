import threading
import datetime
import decimal
import oracledb

DSN = "localhost:1521/XEPDB1"


def clean(value):
    if isinstance(value, decimal.Decimal):
        return int(value) if value == value.to_integral_value() else float(value)
    if isinstance(value, (datetime.datetime, datetime.date)):
        return value.isoformat(sep=" ", timespec="seconds") if isinstance(value, datetime.datetime) else value.isoformat()
    return value


class OracleBackend:
    def __init__(self, ai_password, app_password):
        self.lock = threading.Lock()
        self.ai = oracledb.connect(user="ai_reader", password=ai_password, dsn=DSN)
        cur = self.ai.cursor()
        cur.execute("ALTER SESSION SET CURRENT_SCHEMA = FIA_PROJECT")
        cur.close()
        self.app = oracledb.connect(user="fia_project", password=app_password, dsn=DSN)

    def select(self, sql, binds=None):
        if not sql.lstrip().upper().startswith("SELECT"):
            raise ValueError("Only SELECT statements are allowed here.")
        with self.lock:
            cur = self.ai.cursor()
            cur.execute(sql, binds or {})
            columns = [c[0].lower() for c in cur.description]
            rows = [[clean(v) for v in row] for row in cur.fetchall()]
            cur.close()
        return columns, rows

    def users(self):
        with self.lock:
            cur = self.app.cursor()
            cur.execute(
                "SELECT u.username, u.full_name, r.role_name, u.account_status "
                "FROM app_users u JOIN roles r ON r.role_id = u.role_id ORDER BY u.user_id"
            )
            rows = [
                {"username": a, "full_name": b, "role": c, "status": d}
                for a, b, c, d in cur.fetchall()
            ]
            cur.close()
        return rows

    def call(self, proc, args):
        placeholders = ", ".join(":" + str(i + 1) for i in range(len(args)))
        block = "BEGIN pkg_ui." + proc + "(" + placeholders + "); END;"
        lines = []
        with self.lock:
            cur = self.app.cursor()
            cur.callproc("dbms_output.enable", [None])
            try:
                cur.execute(block, args)
            except oracledb.DatabaseError as e:
                self.app.rollback()
                lines.append("[ERROR] " + str(e).split("\n")[0])
            line_var = cur.var(str, 32767)
            status_var = cur.var(int)
            while True:
                cur.callproc("dbms_output.get_line", (line_var, status_var))
                if status_var.getvalue() != 0:
                    break
                lines.append(line_var.getvalue() or "")
            cur.close()
        return lines
