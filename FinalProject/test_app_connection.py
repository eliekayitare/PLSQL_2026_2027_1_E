import tomllib
import oracledb

with open(".streamlit/secrets.toml", "rb") as file:
    secrets = tomllib.load(file)

config = secrets["app_oracle"]

try:
    connection = oracledb.connect(
        user=config["user"],
        password=config["password"],
        dsn=f'{config["host"]}:{config["port"]}/{config["service_name"]}'
    )

    cursor = connection.cursor()
    cursor.execute("SELECT USER FROM DUAL")

    print("Connected database user:", cursor.fetchone()[0])

    cursor.close()
    connection.close()

except Exception as error:
    print("Connection failed:", error)