import pandas as pd
import requests
import time
import os
from datetime import datetime, timedelta

cities = {
    'beijing': (39.9042, 116.4074), 'shanghai': (31.2304, 121.4737),
    'guangzhou': (23.1291, 113.2644), 'shenzhen': (22.5431, 114.0579),
    'chengdu': (30.5728, 104.0668), 'chongqing': (29.4316, 106.9123),
    'tianjin': (39.0842, 117.2009), 'wuhan': (30.5928, 114.3055),
    'xian': (34.3416, 108.9398), 'hangzhou': (30.2741, 120.1551)
}

# Calculate dates (Current date minus 5 years)
end_date = datetime.now().strftime('%Y-%m-%d')
start_date = (datetime.now() - timedelta(days=5*365)).strftime('%Y-%m-%d')

all_data = []
print(f"Starting download from {start_date} to {end_date}...")

for city, (lat, lon) in cities.items():
    print(f"Downloading {city}...")
    url = f"https://air-quality-api.open-meteo.com/v1/air-quality?latitude={lat}&longitude={lon}&hourly=pm2_5,us_aqi&start_date={start_date}&end_date={end_date}&timezone=Asia/Shanghai&format=csv"
    
    try:
        response = requests.get(url, timeout=20)
        response.raise_for_status() # Throws error if API fails (e.g., 404 or 500)
        
        # Check if we actually got a CSV and not an HTML error page
        if "<html>" in response.text.lower():
            print(f"  -> API Error for {city}: returned HTML instead of CSV.")
            continue

        # Save to temp file
        with open("temp.csv", "w", encoding="utf-8") as f:
            f.write(response.text)
            
        # Read the CSV, skipping metadata and handling bad headers
        try:
            df = pd.read_csv("temp.csv", skiprows=3, names=['time', 'pm2_5', 'us_aqi'])
        except Exception as e:
            print(f"  -> CSV Parse Error for {city}: {e}")
            continue
            
        # Clean the data (Convert to string to avoid NaN errors)
        df['city_name'] = city
        all_data.append(df)
        
        time.sleep(1) # Be polite to the API
        
    except requests.exceptions.RequestException as e:
        print(f"  -> Network Error for {city}: {e}")
        continue

if all_data:
    master_df = pd.concat(all_data, ignore_index=True)
    # Ensure we drop completely empty rows
    master_df = master_df.dropna(subset=['time'])
    output_path = os.path.join("..", "master_air_quality.csv")
    master_df.to_csv(output_path, index=False)
    print(f"Download complete! Total rows: {len(master_df)}")
else:
    print("Failed to download any data.")

if os.path.exists("temp.csv"):
    os.remove("temp.csv")