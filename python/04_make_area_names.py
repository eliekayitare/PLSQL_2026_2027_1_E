import csv
import struct

# ------------------------------ settings ------------------------------
BOUNDARY = r"C:\air_quality_project\data\boundaries\rwa_adm3_2006_NISR_WGS1984_20181002"   # without .shp
CSV_IN   = r"C:\air_quality_project\data\Kigali-Data-Processed.csv"
CSV_OUT  = r"C:\air_quality_project\data\area_names.csv"
# ----------------------------------------------------------------------


def read_dbf(path):
    """Read the table part of the shapefile (the names). Returns a list of dictionaries."""
    with open(path, "rb") as f:
        data = f.read()
    n_rec = struct.unpack("<I", data[4:8])[0]
    hdr_len, rec_len = struct.unpack("<HH", data[8:12])
    fields, pos = [], 32
    while data[pos] != 0x0D:
        fields.append((data[pos:pos + 11].split(b"\x00")[0].decode("ascii"), data[pos + 16]))
        pos += 32
    rows = []
    for i in range(n_rec):
        rec = data[hdr_len + i * rec_len: hdr_len + (i + 1) * rec_len]
        off, row = 1, {}
        for name, length in fields:
            row[name] = rec[off:off + length].decode("utf-8", errors="replace").strip()
            off += length
        rows.append(row)
    return rows


def read_shp(path):
    """Read the shapes (polygons). Returns a list of (bounding box, rings)."""
    with open(path, "rb") as f:
        data = f.read()
    pos, out = 100, []
    while pos < len(data):
        _, clen = struct.unpack(">ii", data[pos:pos + 8])
        pos += 8
        body = data[pos:pos + clen * 2]
        pos += clen * 2
        if struct.unpack("<i", body[:4])[0] == 0:
            out.append((None, []))
            continue
        bbox = struct.unpack("<4d", body[4:36])
        nparts, npts = struct.unpack("<ii", body[36:44])
        parts = list(struct.unpack(f"<{nparts}i", body[44:44 + 4 * nparts])) + [npts]
        off = 44 + 4 * nparts
        flat = struct.unpack(f"<{2 * npts}d", body[off:off + 16 * npts])
        pts = [(flat[2 * i], flat[2 * i + 1]) for i in range(npts)]
        out.append((bbox, [pts[parts[i]:parts[i + 1]] for i in range(nparts)]))
    return out


def point_in_rings(x, y, rings):
    """Ray casting: count how many polygon edges a line from the point crosses. Odd = inside."""
    inside = False
    for ring in rings:
        j = len(ring) - 1
        for i in range(len(ring)):
            xi, yi = ring[i]
            xj, yj = ring[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside = not inside
            j = i
    return inside


def main():
    attrs = read_dbf(BOUNDARY + ".dbf")
    shapes = read_shp(BOUNDARY + ".shp")

    # 1. the centre point of every tile = average lat and lon of its readings
    total = {}      # tile_id -> [sum lat, sum lon, count]
    with open(CSV_IN, "r", encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            tile, lat, lon = row["tile_id"].strip(), row["lat"].strip(), row["lon"].strip()
            if tile and lat and lon:
                t = total.setdefault(int(float(tile)), [0.0, 0.0, 0])
                t[0] += float(lat)
                t[1] += float(lon)
                t[2] += 1

    # 2. which sector contains each centre point
    with open(CSV_OUT, "w", newline="", encoding="utf-8") as out:
        w = csv.writer(out)
        w.writerow(["area_id", "center_lat", "center_lon", "sector_code", "sector_name", "district_name", "province_name"])
        missing = 0
        for tile in sorted(total):
            s_lat, s_lon, n = total[tile]
            lat, lon = round(s_lat / n, 6), round(s_lon / n, 6)
            found = None
            for k, (bbox, rings) in enumerate(shapes):
                if bbox and bbox[0] <= lon <= bbox[2] and bbox[1] <= lat <= bbox[3] and point_in_rings(lon, lat, rings):
                    found = attrs[k]
                    break
            if found is None:
                missing += 1
                w.writerow([tile, lat, lon, "", "", "", ""])
            else:
                w.writerow([tile, lat, lon, found["ADM3_PCODE"], found["ADM3_EN"], found["ADM2_EN"], found["ADM1_EN"]])
    print(f"{len(total):,} tiles written to {CSV_OUT}   (tiles without a sector: {missing})")


if __name__ == "__main__":
    main()
