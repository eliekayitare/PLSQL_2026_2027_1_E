import oracledb
import matplotlib.pyplot as plt
conn = oracledb.connect(
    user="MOTO_SALES",
    password="MOTO1212", 
    dsn="localhost:1521/xepdb1"
)
cursor = conn.cursor()

# 1. Query: Total Sales Revenue by Brand
cursor.execute("""
    SELECT b.brand_name, NVL(SUM(s.sale_price), 0) AS total_revenue
    FROM sales s
    JOIN listings l ON s.listing_id = l.listing_id
    JOIN motorcycles mc ON l.motorcycle_id = mc.motorcycle_id
    JOIN models m ON mc.model_id = m.model_id
    JOIN brands b ON m.brand_id = b.brand_id
    GROUP BY b.brand_name
    ORDER BY total_revenue DESC
""")
brand_rows = cursor.fetchall()
brands = [row[0] for row in brand_rows]
revenues = [float(row[1]) for row in brand_rows]

# Draw and save Bar Chart
plt.figure(figsize=(8, 4.5))
plt.bar(brands, revenues, color="#2ecc3b", edgecolor="#0b2626")
plt.title("Total Sales Revenue by Brand ", fontsize=13, fontweight="bold")
plt.xlabel("Brand")
plt.ylabel("Revenue")
plt.xticks(rotation=30, ha="right")
plt.tight_layout()
plt.savefig("brand_revenue.png", dpi=150)
plt.close()

cursor.execute("""
    SELECT listing_status, COUNT(*) AS total_count
    FROM listings
    GROUP BY listing_status
    ORDER BY total_count DESC
""")
status_rows = cursor.fetchall()
statuses = [row[0] for row in status_rows]
counts = [int(row[1]) for row in status_rows]

# Draw and save Pie Chart
plt.figure(figsize=(6, 4.5))
plt.pie(counts, labels=statuses, autopct="%1.1f%%", startangle=140, colors=["#2ecc3b", "#f59e0b", "#0284c7", "#ef4444"])
plt.title("Motorcycle Listings by Status", fontsize=13, fontweight="bold")
plt.tight_layout()
plt.savefig("listing_status.png", dpi=150)
plt.close()

cursor.close()
conn.close()
print("Charts saved: brand_revenue.png and listing_status.png")
