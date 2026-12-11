"""
Download USGS earthquakes (M2.5+, 2021-2026) one month at a time.
The USGS API caps responses at 20,000 rows, so we fetch month by month.
Re-running skips months that are already downloaded.
"""
import os
import time
import urllib.request
from datetime import date

BASE = "https://earthquake.usgs.gov/fdsnws/event/1/query"
os.makedirs("raw", exist_ok=True)

for year in range(2021, 2027):
    for month in range(1, 13):
        start = date(year, month, 1)
        end = date(year + 1, 1, 1) if month == 12 else date(year, month + 1, 1)
        fname = f"raw/eq_{year}_{month:02d}.csv"
        if os.path.exists(fname):
            continue
        url = (f"{BASE}?format=csv&starttime={start}&endtime={end}"
               f"&minmagnitude=2.5&orderby=time-asc")
        print("Downloading", fname)
        urllib.request.urlretrieve(url, fname)
        time.sleep(1)  # rate limit

print("Done.")
