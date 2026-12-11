
import os
import sys
import oracledb


def main():
    username = os.getenv("ORACLE_USER")
    password = os.getenv("ORACLE_PASSWORD")
    dsn = os.getenv("ORACLE_DSN")

    if not all([username, password, dsn]):
        print("ERROR: Oracle connection variables are missing.")
        sys.exit(1)

    print("\nORACLE READ-ONLY CONNECTION TEST")
    print("=" * 55)

    try:
        with oracledb.connect(
            user=username,
            password=password,
            dsn=dsn
        ) as connection:

            with connection.cursor() as cursor:

                cursor.execute("SELECT USER FROM DUAL")
                connected_user = cursor.fetchone()[0]

                print(f"Connected user: {connected_user}")

                views = {
                    "Historical prices":
                        "COMMODITY_PROJECT.VW_AI_MARKET_PRICE_HISTORY",

                    "Forecast results":
                        "COMMODITY_PROJECT.VW_AI_FORECAST_RESULTS",

                    "Price alerts":
                        "COMMODITY_PROJECT.VW_AI_PRICE_ALERTS",
                }

                for label, view_name in views.items():
                    cursor.execute(
                        f"SELECT COUNT(*) FROM {view_name}"
                    )

                    count = cursor.fetchone()[0]

                    print(f"{label}: {count:,} records")

                if connected_user != "AI_READONLY":
                    raise RuntimeError(
                        "Connected user is not AI_READONLY."
                    )

        print("\nORACLE CONNECTION TEST: PASSED")

    except Exception as error:
        print("\nORACLE CONNECTION TEST: FAILED")
        print(f"Error: {error}")
        sys.exit(1)


if __name__ == "__main__":
    main()
