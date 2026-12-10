import csv
from db_config import connect

CSV_FILE = r"C:\air_quality_project\data\area_names.csv"


def main():
    sectors, areas = {}, []
    with open(CSV_FILE, "r", encoding="utf-8", newline="") as f:
    for row in csv.DictReader(f):
     if row["sector_code"]:
     sectors[row["sector_code"]] = (row["sector_code"], row["sector_name"],
                                               row["district_name"], row["province_name"])
    areas.append((row["sector_code"], int(row["area_id"])))

    connection = connect()
    cursor = connection.cursor()

    cursor.execute("UPDATE grid_areas SET sector_code = NULL")
    cursor.execute("DELETE FROM sectors")

    cursor.executemany("INSERT INTO sectors (sector_code, sector_name, district_name, province_name) "
                       "VALUES (:1, :2, :3, :4)", list(sectors.values()))
    cursor.executemany("UPDATE grid_areas SET sector_code = :1 WHERE area_id = :2", areas)
    connection.commit()

    cursor.execute("SELECT COUNT(*) FROM sectors")
    n_sectors = cursor.fetchone()[0]
    cursor.execute("SELECT COUNT(*) FROM grid_areas WHERE sector_code IS NOT NULL")
    n_linked = cursor.fetchone()[0]
    cursor.execute("SELECT COUNT(*) FROM grid_areas WHERE sector_code IS NULL")
    n_unlinked = cursor.fetchone()[0]
    cursor.close()
    connection.close()

    print(f"Sectors in Oracle ............ {n_sectors}")
    print(f"Areas linked to a sector ..... {n_linked:,}")
    print(f"Areas without a sector ....... {n_unlinked:,}")


if __name__ == "__main__":
    main()
