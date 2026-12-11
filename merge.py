"""
Combine all monthly CSVs in raw/ into earthquakes_all.csv with a single header.
"""
import glob

files = sorted(glob.glob("raw/eq_*.csv"))
rows = 0
with open("earthquakes_all.csv", "w", encoding="utf-8", newline="") as out:
    for i, f in enumerate(files):
        with open(f, encoding="utf-8") as inp:
            header = inp.readline()
            if i == 0:
                out.write(header)
            for line in inp:
                out.write(line)
                rows += 1

print("Files merged:", len(files))
print("Data rows:   ", rows)
