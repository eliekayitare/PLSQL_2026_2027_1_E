"""db_config.py - one place for the database connection settings.

The password is NOT stored in the code. Set it once per terminal:
    PowerShell :  $env:AGRI_DB_PASSWORD = "<your password>"
    bash       :  export AGRI_DB_PASSWORD="<your password>"
If it is not set, the scripts ask for it.
"""
import getpass
import os

DB_USER = os.environ.get("AGRI_DB_USER", "danny")
DB_DSN = os.environ.get("AGRI_DB_DSN", "localhost:1521/xepdb1")


def db_params():
    pwd = os.environ.get("AGRI_DB_PASSWORD")
    if not pwd:
        pwd = getpass.getpass(f"Oracle password for {DB_USER}@{DB_DSN}: ")
        os.environ["AGRI_DB_PASSWORD"] = pwd
    return dict(user=DB_USER, password=pwd, dsn=DB_DSN)
