import json
import oracledb
from pathlib import Path
from shapely.geometry import Point, shape
from getpass import getpass
from collections import Counter

BASE_DIR = Path(__file__).resolve().parent.parent
BOUNDARY_DIR = BASE_DIR / "Datasets" / "boundaries"


def load_boundaries(filename):
    with open(BOUNDARY_DIR / filename, encoding="utf-8") as f:
        data = json.load(f)

    return [
        (
            feature["properties"]["shapeName"],
            shape(feature["geometry"])
        )
        for feature in data["features"]
    ]


provinces = load_boundaries("rwanda_adm1.geojson")
districts = load_boundaries("rwanda_adm2.geojson")


def find_location(point, boundaries):
    matches = [
        name for name, geometry in boundaries
        if geometry.covers(point)
    ]

    if len(matches) == 1:
        return matches[0]

    return "UNKNOWN"


connection = oracledb.connect(
    user="BLOOD_BANK_PROJ",
    password=getpass("Enter Oracle password: "),
    dsn="localhost:1521/XEPDB1"
)

cursor = connection.cursor()

cursor.execute("""
    SELECT FACILITY_ID, LATITUDE, LONGITUDE
    FROM FACILITIES
    WHERE LATITUDE IS NOT NULL
      AND LONGITUDE IS NOT NULL
""")

facilities = cursor.fetchall()

updates = []
province_counts = Counter()
district_counts = Counter()

matched = 0
unmatched = 0

for facility_id, latitude, longitude in facilities:

    point = Point(float(longitude), float(latitude))

    province = find_location(point, provinces)
    district = find_location(point, districts)

    if province == "UNKNOWN" or district == "UNKNOWN":
        unmatched += 1
        source = "GEOGRAPHICAL_REVIEW_REQUIRED"
    else:
        matched += 1
        source = "OSM_GEOBOUNDARIES"

    province_counts[province] += 1
    district_counts[district] += 1

    updates.append((
        province,
        district,
        source,
        facility_id
    ))

print("\nPROVINCE DISTRIBUTION")
print("-" * 40)

for name, total in sorted(province_counts.items()):
    print(f"{name}: {total}")

print("\nDISTRICT DISTRIBUTION")
print("-" * 40)

for name, total in sorted(district_counts.items()):
    print(f"{name}: {total}")

print("\nLOCATION MATCHING RESULTS")
print("-" * 40)
print("Total facilities:", len(facilities))
print("Matched facilities:", matched)
print("Unmatched facilities:", unmatched)

confirmation = input(
    "\nSave these changes to Oracle? (yes/no): "
)

try:
    if confirmation.strip().lower() == "yes":
        cursor.executemany("""
            UPDATE FACILITIES
            SET PROVINCE = :1,
                DISTRICT = :2,
                LOCATION_SOURCE = :3
            WHERE FACILITY_ID = :4
        """, updates)

        connection.commit()

        print("\nDATABASE UPDATE COMPLETED")
        print("Updated facilities:", len(updates))

    else:
        connection.rollback()
        print("No database changes saved.")

except Exception:
    connection.rollback()
    raise

finally:
    cursor.close()
    connection.close()