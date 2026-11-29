import pandas as pd
import numpy as np
import oracledb
from sklearn.model_selection import train_test_split
from sklearn.linear_model import LinearRegression
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import mean_squared_error

# 1. connect to oracle database
# note: you might need to install oracledb: pip install oracledb
print("connecting to oracle...")
connection = oracledb.connect(
    user="lecturer",
    password="AUCA2025",
    dsn="localhost:1521/XEPDB1"
)

# 2. fetch the data for beijing
print("fetching data for beijing...")
query = """
    select reading_time, us_aqi 
    from air_quality_readings r
    join cities c on r.city_id = c.city_id
    where c.city_name = 'beijing'
    order by reading_time
"""
df = pd.read_sql(query, con=connection)
# force all column names to lowercase to avoid KeyError
df.columns = df.columns.str.lower()

print(f"fetched {len(df)} rows.")

# 3. feature engineering (create lag features)
# we want to predict tomorrow's aqi based on today's aqi and yesterday's aqi
df['aqi_lag_1'] = df['us_aqi'].shift(1) # yesterday
df['aqi_lag_2'] = df['us_aqi'].shift(2) # 2 days ago
df['aqi_lag_3'] = df['us_aqi'].shift(3) # 3 days ago

# drop rows with missing values (the first 3 rows will be nan)
df = df.dropna()

# define x (features) and y (target)
x = df[['aqi_lag_1', 'aqi_lag_2', 'aqi_lag_3']]
y = df['us_aqi']

# split into training and testing sets (80% train, 20% test)
x_train, x_test, y_train, y_test = train_test_split(x, y, test_size=0.2, random_state=42)

# 4. train model 1: linear regression
print("training linear regression...")
lr_model = LinearRegression()
lr_model.fit(x_train, y_train)
lr_predictions = lr_model.predict(x_test)
lr_rmse = np.sqrt(mean_squared_error(y_test, lr_predictions))

# 5. train model 2: random forest
print("training random forest...")
rf_model = RandomForestRegressor(n_estimators=100, random_state=42)
rf_model.fit(x_train, y_train)
rf_predictions = rf_model.predict(x_test)
rf_rmse = np.sqrt(mean_squared_error(y_test, rf_predictions))

# 6. compare the models
print("\n--- model comparison ---")
print(f"linear regression rmse: {lr_rmse:.2f}")
print(f"random forest rmse: {rf_rmse:.2f}")

# pick the best model
if lr_rmse < rf_rmse:
    best_model = lr_model
    best_name = "linear regression"
else:
    best_model = rf_model
    best_name = "random forest"

print(f"best model: {best_name}")

# 7. predict tomorrow's aqi
# we use the last 3 days of actual data to predict tomorrow
last_3_days = x.tail(1)
tomorrow_prediction = best_model.predict(last_3_days)[0]

print(f"\n--- prediction ---")
print(f"predicted aqi for tomorrow in beijing: {tomorrow_prediction:.2f}")