"""
BikeFlow - get_station_capacity.py
Author : Kavumbagu Nicolas | ID: 28289
Downloads the real station list (with capacity) from Capital Bikeshare's
public GBFS feed and saves it as a CSV that Oracle can read.
Trip files use the station 'short_name' (e.g. 31727) as start_station_id.
"""
import csv
import json
import urllib.request

FEED = "https://gbfs.capitalbikeshare.com/gbfs/gbfs.json"
OUT = r"C:\bikeflow\data\station_capacity.csv"


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "BikeFlow student project"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


# 1. The auto-discovery file lists every feed; find station_information
feeds = get(FEED)["data"]
lang = "en" if "en" in feeds else next(iter(feeds))
url = next(f["url"] for f in feeds[lang]["feeds"] if f["name"] == "station_information")
print("Station feed:", url)

# 2. Download the stations
stations = get(url)["data"]["stations"]

# 3. Save as CSV with Unix line endings (same as the trip file)
with open(OUT, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f, lineterminator="\n")
    w.writerow(["short_name", "station_name", "lat", "lon", "capacity"])
    for s in stations:
        name = s.get("name", "")
        if isinstance(name, list):          # newer GBFS versions use a list
            name = name[0].get("text", "")
        w.writerow([s.get("short_name", ""), name,
                    s.get("lat", ""), s.get("lon", ""), s.get("capacity", "")])

print(len(stations), "stations written to", OUT)
print("Example:", stations[0].get("short_name"), "| capacity", stations[0].get("capacity"))
