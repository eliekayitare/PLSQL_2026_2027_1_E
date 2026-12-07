import pandas as pd
import requests

url = "https://ghoapi.azureedge.net/api/SA_0000001688"

params = {
    "$filter": "SpatialDim eq 'RWA' and Dim1 eq 'SEX_BTSX' and TimeDim ge 2000 and TimeDim le 2024"
}

response = requests.get(url, params=params, timeout=60)
response.raise_for_status()

data = response.json()["value"]

df = pd.DataFrame(data)

df = df[["SpatialDim", "TimeDim", "NumericValue"]]

df.columns = ["country", "year", "consumption"]

df = df.sort_values("year")

print(df.to_string(index=False))

print("\nTotal rows:", len(df))
print("Missing values:", df["consumption"].isna().sum())
print("Duplicate years:", df["year"].duplicated().sum())

expected_years = set(range(2000, 2025))
actual_years = set(df["year"])

print("Missing years:", sorted(expected_years - actual_years))
print("Negative values:", (df["consumption"] < 0).sum())

df.to_csv("data/rwanda_alcohol_history.csv", index=False)

print("\nCSV file saved successfully.")