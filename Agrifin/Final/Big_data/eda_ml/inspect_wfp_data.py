import pandas as pd
import numpy as np
from pathlib import Path

# Configuration
DATA_DIR = Path(__file__).resolve().parents[4] / "Data_Set"
CSV_PATH = DATA_DIR / "wfp_food_prices_rwa.csv"
MARKETS_CSV_PATH = DATA_DIR / "wfp_markets_rwa.csv"

def inspect_data():
    print("=" * 60)
    print("🔍 WFP RWANDA DATA INSPECTION REPORT")
    print("=" * 60)
    
    # 1. Check file existence and size
    csv_file = Path(CSV_PATH)
    if not csv_file.exists():
        print(f"❌ ERROR: File not found at {CSV_PATH}")
        return
    
    file_size_mb = csv_file.stat().st_size / (1024 * 1024)
    print(f"📁 File: {CSV_PATH}")
    print(f"💾 Size: {file_size_mb:.2f} MB")
    
    # 2. Read with robust settings for messy real-world data
    try:
        # Try reading with no header first to see raw structure
        df_raw = pd.read_csv(
            CSV_PATH, 
            header=None, 
            nrows=5,
            encoding='utf-8',
            on_bad_lines='warn'
        )
        print("\n👀 RAW STRUCTURE (First 5 rows, no header):")
        print(df_raw.head())
        print(f"   Columns detected: {len(df_raw.columns)}")
        
        # Now try reading with proper parsing
        # Normalize the CSV's admin, market, commodity, and price column names.
        expected_cols = [
            'date', 'province', 'district', 'market_name', 'market_id', 
            'latitude', 'longitude', 'category', 'commodity', 'commodity_code', 
            'unit', 'price_flag', 'price_type', 'currency', 'price_rwf', 'price_usd'
        ]
        
        df = pd.read_csv(
            CSV_PATH,
            names=expected_cols,
            header=0,
            encoding='utf-8',
            on_bad_lines='skip',
            dtype={
                'market_id': str,
                'commodity_code': str,
                'price_rwf': float,
                'price_usd': float,
                'latitude': float,
                'longitude': float
            }
        )
        
        print(f"\n✅ Successfully loaded {len(df):,} rows")
        print(f"📊 Shape: {df.shape[0]:,} rows × {df.shape[1]} columns")
        
        # 3. Row count verification
        expected_rows = 157793
        actual_rows = len(df)
        if abs(actual_rows - expected_rows) > 1000:
            print(f"⚠️  ROW COUNT MISMATCH: Expected ~{expected_rows:,}, got {actual_rows:,}")
        else:
            print(f"✅ Row count matches expectation (~{expected_rows:,})")
            
        # 4. Null analysis
        print("\n🔎 NULL VALUE ANALYSIS:")
        null_counts = df.isnull().sum()
        null_pct = (null_counts / len(df) * 100).round(2)
        null_report = pd.DataFrame({'Null Count': null_counts, 'Null %': null_pct})
        null_report = null_report[null_report['Null Count'] > 0].sort_values('Null Count', ascending=False)
        
        if null_report.empty:
            print("   ✅ No null values found!")
        else:
            print(null_report.to_string())
            
        # 5. Outlier detection for prices
        print("\n📈 PRICE OUTLIER ANALYSIS (RWF):")
        price_stats = df['price_rwf'].describe()
        print(price_stats.to_string())
        
        # IQR method for outliers
        Q1 = df['price_rwf'].quantile(0.25)
        Q3 = df['price_rwf'].quantile(0.75)
        IQR = Q3 - Q1
        lower_fence = Q1 - 1.5 * IQR
        upper_fence = Q3 + 1.5 * IQR
        
        outliers = df[(df['price_rwf'] < lower_fence) | (df['price_rwf'] > upper_fence)]
        print(f"   🔴 Outliers detected: {len(outliers):,} ({len(outliers)/len(df)*100:.2f}%)")
        print(f"      Lower fence: {lower_fence:,.2f} RWF")
        print(f"      Upper fence: {upper_fence:,.2f} RWF")
        
        if len(outliers) > 0:
            print("\n   Top 10 highest outlier prices:")
            print(outliers.nlargest(10, 'price_rwf')[['date', 'market_name', 'commodity', 'price_rwf']].to_string(index=False))
            
        # 6. Date range check
        print("\n📅 DATE RANGE:")
        print(f"   Earliest: {df['date'].min()}")
        print(f"   Latest:   {df['date'].max()}")
        
        # 7. Unique value counts for key dimensions
        print("\n🏷️  DIMENSION UNIQUENESS:")
        print(f"   Provinces:     {df['province'].nunique()}")
        print(f"   Districts:     {df['district'].nunique()}")
        print(f"   Markets:       {df['market_name'].nunique()}")
        print(f"   Commodities:   {df['commodity'].nunique()}")
        print(f"   Categories:    {df['category'].nunique()}")
        
        # 8. Sample commodity name variations (for standardization planning)
        print("\n🔤 SAMPLE COMMODITY NAMES (first 20 unique):")
        print(df['commodity'].dropna().unique()[:20])
        
        # 9. Encoding check
        print("\n🔣 ENCODING CHECK:")
        try:
            df_test = pd.read_csv(CSV_PATH, nrows=100, encoding='utf-8')
            print("   ✅ UTF-8 encoding confirmed")
        except UnicodeDecodeError:
            print("   ⚠️  UTF-8 failed, trying latin-1...")
            try:
                df_test = pd.read_csv(CSV_PATH, nrows=100, encoding='latin-1')
                print("   ✅ Latin-1 encoding works")
            except Exception as e:
                print(f"   ❌ Encoding error: {e}")
                
        print("\n" + "=" * 60)
        print("✅ INSPECTION COMPLETE - Ready for schema design!")
        print("=" * 60)
        
    except Exception as e:
        print(f"\n❌ CRITICAL ERROR during inspection: {type(e).__name__}: {e}")
        print("   The CSV may have unusual formatting. Consider opening in Excel/VS Code to verify structure.")

if __name__ == "__main__":
    inspect_data()