import pandas as pd
import oracledb
import getpass

# --------------------------------------------------
# CONFIGURATION
# --------------------------------------------------

CSV_FILE = "/home/my/PLSQL/RWA_RTFP_mkt_2007_2026-11-17.csv"

BATCH_ID = 1
CHUNK_SIZE = 500

ORACLE_DSN = "localhost:1521/XEPDB1"

PRODUCTS = [
    "bananas",
    "beans",
    "cabbage",
    "cassava",
    "cassava_flour",
    "cassava_leaves",
    "maize",
    "maize_fao",
    "maize_flour",
    "meat_beef",
    "potatoes",
    "rice",
    "sorghum"
]

# --------------------------------------------------
# ORACLE CONNECTION
# --------------------------------------------------

oracledb.init_oracle_client(
    lib_dir="/opt/oracle/instantclient_23_26"
)

username = input("Oracle username: ")
password = getpass.getpass("Oracle password: ")

connection = None
cursor = None

# --------------------------------------------------
# INSERT STATEMENT
# --------------------------------------------------

INSERT_SQL = """
    INSERT INTO AGRO_STG_MARKET_PRICES (
        BATCH_ID,
        SOURCE_GEO_ID,
        MARKET_NAME,
        DISTRICT,
        PROVINCE,
        LATITUDE_RAW,
        LONGITUDE_RAW,
        PRICE_DATE_RAW,
        PRODUCT_CODE,
        ORIGINAL_SOURCE_PRICE_RAW,
        OPEN_PRICE_RAW,
        HIGH_PRICE_RAW,
        LOW_PRICE_RAW,
        CLOSE_PRICE_RAW,
        INFLATION_RATE_RAW,
        INFLATION_TRUST_SCORE_RAW
    )
    VALUES (
        :1, :2, :3, :4, :5, :6, :7, :8,
        :9, :10, :11, :12, :13, :14, :15, :16
    )
"""

# --------------------------------------------------
# CONVERT MISSING VALUES TO ORACLE NULL
# --------------------------------------------------

def raw_value(value):

    if pd.isna(value):
        return None

    return str(value)


# --------------------------------------------------
# MAIN IMPORT PROCESS
# --------------------------------------------------

try:

    connection = oracledb.connect(
        user=username,
        password=password,
        dsn=ORACLE_DSN
    )

    cursor = connection.cursor()

    print("\nConnected to Oracle Database.")

    # Clear previous staging records for this batch.
    # This makes restarting the import safe.

    cursor.execute(
        """
        DELETE FROM AGRO_STG_MARKET_PRICES
        WHERE BATCH_ID = :batch_id
        """,
        {"batch_id": BATCH_ID}
    )

    connection.commit()

    print("Previous staging records cleared.")

    total_inserted = 0

    # Read CSV in manageable chunks.

    for chunk_number, chunk in enumerate(
        pd.read_csv(
            CSV_FILE,
            dtype=str,
            chunksize=CHUNK_SIZE
        ),
        start=1
    ):

        records = []

        for row in chunk.to_dict("records"):

            for product in PRODUCTS:

                record = (
                    BATCH_ID,
                    raw_value(row["geo_id"]),
                    raw_value(row["mkt_name"]),
                    raw_value(row["adm2_name"]),
                    raw_value(row["adm1_name"]),
                    raw_value(row["lat"]),
                    raw_value(row["lon"]),
                    raw_value(row["price_date"]),
                    product,
                    raw_value(row[product]),
                    raw_value(row[f"o_{product}"]),
                    raw_value(row[f"h_{product}"]),
                    raw_value(row[f"l_{product}"]),
                    raw_value(row[f"c_{product}"]),
                    raw_value(row[f"inflation_{product}"]),
                    raw_value(row[f"trust_{product}"])
                )

                records.append(record)

        cursor.executemany(INSERT_SQL, records)

        connection.commit()

        total_inserted += len(records)

        print(
            f"Chunk {chunk_number}: "
            f"{len(records)} records inserted. "
            f"Total: {total_inserted}"
        )

    print("\n===================================")
    print("DATASET IMPORT COMPLETED!")
    print("Total staging records:", total_inserted)
    print("Import batch:", BATCH_ID)
    print("===================================")

except Exception as error:

    if connection:
        connection.rollback()

    print("\nIMPORT FAILED:")
    print(error)

finally:

    if cursor:
        cursor.close()

    if connection:
        connection.close()

    print("\nOracle connection closed.")