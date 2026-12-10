
import csv
import fiona
from shapely.geometry import shape
from shapely.ops import transform
from pyproj import CRS, Geod, Transformer

source_file = "data/dataraw/GRID3_COD_roads_v1_0_8539984514024829388.gpkg"
output_file = "data/dataprocessed/GRID_COD_roads_v1_0_6463170744826646248.csv"

layer = fiona.listlayers(source_file)[0]
geod = Geod(ellps="WGS84")

with fiona.open(source_file, layer=layer) as src:
    crs = CRS.from_user_input(src.crs_wkt or src.crs)

    transformer = Transformer.from_crs(
        crs, "EPSG:4326", always_xy=True
    )

    with open(output_file, "w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)

        writer.writerow([
            "source_feature_id",
            "road_name",
            "road_class",
            "surface_type",
            "length_km",
            "speed_kph",
            "source_id",
            "iso3",
            "geometry_valid"
        ])

        count = 0

        for feature in src:
            p = feature["properties"]
            geometry = feature["geometry"]

            valid = 1
            length_km = ""

            try:
                if not geometry:
                    raise ValueError("missing geometry")

                geom = shape(geometry)

                if geom.is_empty or not geom.is_valid:
                    raise ValueError("invalid geometry")

                geom = transform(transformer.transform, geom)
                length_km = round(
                    geod.geometry_length(geom) / 1000, 3
                )

                if length_km <= 0:
                    raise ValueError("invalid length")

            except Exception:
                valid = 0

            writer.writerow([
                p.get("grid3_id") or p.get("OBJECTID"),
                p.get("names"),
                p.get("class"),
                p.get("road_surface"),
                length_km,
                p.get("speed_estimate"),
                p.get("source_id"),
                p.get("iso3"),
                valid
            ])

            count += 1

            if count % 100000 == 0:
                print("processed:", count)

print("total processed:", count)
print("csv created:", output_file)
