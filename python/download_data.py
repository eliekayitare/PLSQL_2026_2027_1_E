import pandas as pd
import requests
import time
import os

# 1. define the 10 cities and their coordinates
cities = {
    'beijing': (39.9042, 116.4074),
    'shanghai': (31.2304, 121.4737),
    'guangzhou': (23.1291, 113.2644),
    'shenzhen': (22.5431, 114.0579),
    'chengdu': (30.5728, 104.0668),
    'chongqing': (29.4316, 106.9123),
    'tianjin': (39.0842, 117.2009),
    'wuhan': (30.5928, 114.3055),
    'xian': (34.3416, 108.9398),
    'hangzhou': (30.2741, 120.1551)
}

all_data = []

print("starting download... this will take a minute.")

for city, (lat, lon) in cities.items():
    print(f"downloading data for {city}...")
    
    # construct the api url
    url = f"https://air-quality-api.open-meteo.com/v1/air-quality?latitude={lat}&longitude={lon}&hourly=pm2_5,us_aqi&start_date=2021-01-01&end_date=2023-12-31&timezone=Asia/Shanghai&format=csv"
    
    # download the file
    response = requests.get(url)
    
    # save it temporarily so pandas can read it easily
    with open("temp.csv", "w", encoding="utf-8") as f:
        f.write(response.text)
        
    # read the csv, skipping the first 3 lines (metadata and blank line)
    # we explicitly name the columns to avoid the weird api headers
    df = pd.read_csv("temp.csv", skiprows=3, names=['time', 'pm2_5', 'us_aqi'])
    
    # add a city column
    df['city_name'] = city
    
    # append to our master list
    all_data.append(df)
    
    # sleep for 1 second to be polite to the free api
    time.sleep(1)

# combine all cities into one big dataframe
master_df = pd.concat(all_data, ignore_index=True)

# save to a clean master csv file in the main project folder
# we use os.path.join to put it in the parent folder (PLSQL_2026_2027_1_E)
output_path = os.path.join("..", "master_air_quality.csv")
master_df.to_csv(output_path, index=False)

# clean up the temp file
if os.path.exists("temp.csv"):
    os.remove("temp.csv")

print(f"download complete! check the master_air_quality.csv file. total rows: {len(master_df)}")