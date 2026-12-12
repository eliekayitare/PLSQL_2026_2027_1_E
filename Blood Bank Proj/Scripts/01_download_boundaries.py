import requests
import json
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = BASE_DIR / "datasets" / "boundaries"

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

for level in ["ADM1", "ADM2"]:
    print(f"Downloading Rwanda {level}...")

    api_url = (
        "https://www.geoboundaries.org/api/"
        f"current/gbOpen/RWA/{level}/"
    )

    response = requests.get(api_url, timeout=120)
    response.raise_for_status()
    metadata = response.json()

    geo_response = requests.get(
        metadata["gjDownloadURL"],
        timeout=120
    )
    geo_response.raise_for_status()
    data = geo_response.json()

    output_file = OUTPUT_DIR / f"rwanda_{level.lower()}.geojson"

    with open(output_file, "w", encoding="utf-8") as f:
        json.dump(data, f)

    print("Records:", len(data["features"]))
    print("Saved to:", output_file)

print("DOWNLOAD COMPLETED")