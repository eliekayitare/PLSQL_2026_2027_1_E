# Rwanda AgroConnect
## Agricultural Market Intelligence and Decision Support System

Rwanda AgroConnect is a web-based agricultural market intelligence and decision support system designed to help farmers in Rwanda explore historical market prices, compare market options, understand price trends, and access agricultural guidance.

**Important:** The system presents historical market information and experimental forecasts. It does not set prices, guarantee future prices, or replace direct verification with buyers and markets.

## Main features

- **Role-based access:** Farmer, Agriculture Officer, and Administrator roles.
- **Market intelligence:** Compare available market prices using Oracle PL/SQL procedures.
- **Price analysis:** Explore monthly price trends, province-level comparisons, and market rankings.
- **Price forecasting:** View an experimental 2027 bean-price forecast.
- **AI agricultural assistant:** Ask agriculture-related questions and receive AI-generated guidance.
- **User management:** Administrators can grant or revoke the Agriculture Officer role.
- **Database auditing:** Triggers record changes to market prices and transport-cost records.
- **Data validation:** Staging and validation objects support controlled data loading.

## Technology stack

- Oracle Database 21c XE
- SQL and PL/SQL
- PHP 8.5 with OCI8
- HTML, CSS, and JavaScript
- Python, pandas, matplotlib, scikit-learn, and python-oracledb
- Groq API for the AI assistant

## Project structure

```text
FinalProject/
├── sql/                         # Database tables, packages, procedures, triggers
├── python/
│   ├── notebooks/               # Data analysis and prediction notebook
│   └── outputs/                 # Charts and forecast result files
├── website/
│   ├── api/                     # PHP API endpoints
│   ├── assets/                  # CSS and images
│   ├── config/                  # Database connection configuration
│   ├── includes/                # Authentication and session helpers
│   ├── pages/                   # Website pages and dashboards
│   └── index.php
├── import_dataset_to_staging.py # Dataset import utility
└── test_oracle_connection.py    # Oracle connectivity check
```

## User roles

| Role | Main access |
|---|---|
| FARMER | Farmer dashboard, market intelligence, price analysis, forecasting, AI assistant |
| AGRICULTURE_OFFICER | Officer dashboard, shared analysis and assistant features |
| ADMINISTRATOR | Administrator dashboard, user-role management, shared features |

Public registration creates a Farmer account. Access to protected pages is checked on the server.

## Database setup

1. Install and start Oracle Database 21c XE.
2. Create or select the project schema and connect using SQL Developer.
3. Run the SQL scripts in `sql/` in their numbered order, starting with table creation and seed data, followed by staging/loading, market intelligence, analytics, and triggers.
4. Review the scripts before execution and use the intended project schema.
5. Configure the PHP Oracle connection using Apache environment variables. Do not put real passwords or API keys in source control.

The PHP configuration reads these environment variables:

- `AGRO_DB_USERNAME`
- `AGRO_DB_PASSWORD`

The AI assistant also requires the Groq API key to be configured on the server as an environment variable expected by the PHP API. Keep all credentials outside the repository.

## Python environment

Create and activate a virtual environment, then install the required packages used by the notebook and scripts. The analysis uses Python packages including pandas, matplotlib, scikit-learn, and python-oracledb.

The analysis notebook is:

`python/notebooks/01_agroconnect_data_analysis.ipynb`

The dataset used in the project is the Rwanda food-price dataset sourced from World Bank / WFP / FAO and other sources. The original CSV is not necessarily included in this repository; obtain it from its source and configure the import workflow accordingly.

## Data overview

The loaded analytical dataset contains:

- 347,984 valid market-price records
- 112 market labels, including the aggregate Market Average series
- 13 agricultural products
- 239 monthly observations from January 2007 to November 2026
- 0 rejected records in the completed import batch

Inflation values are missing for 17,472 records, all from 2007. Missing inflation values were not treated as zero.

## Forecasting notes

The project evaluates several models for bean prices. The best tested model was a Random Forest using lag features:

- MAE: 119.11 RWF/kg
- RMSE: 176.64 RWF/kg
- R²: 0.0218

The 2027 forecast is experimental. Its low R² indicates that the model explains little of the variation in the held-out test period. Recursive multi-month forecasts can accumulate error and must not be interpreted as guaranteed future prices.

## Running the website

1. Configure Apache with the `website/` directory as its document root.
2. Enable PHP OCI8 and PHP cURL.
3. Configure the database and AI API credentials in the server environment.
4. Restart Apache after changing environment variables.
5. Open the configured local website hostname in a browser.

The application requires a reachable Oracle database. The AI assistant additionally requires internet access to the configured AI provider.


Add final screenshots to a `docs/screenshots/` folder and reference them here. Recommended screenshots:

- Landing page
- Farmer dashboard
- Market comparison
- Price analysis charts
- Price forecast page
- AI assistant
- Administrator user management

## Screenshots

### Oracle Database

![Database summary](docs/screenshots/oracle_database_summary.png)

![Market price records](docs/screenshots/oracle_market_price_records.png)

![Dataset coverage](docs/screenshots/oracle_dataset_coverage.png)

![PL/SQL packages and objects](docs/screenshots/oracle_plsql_objects.png)

![Audit triggers](docs/screenshots/oracle_audit_triggers.png)

![Product price summary](docs/screenshots/oracle_product_price_summary.png)

### Website Application

![Website screenshot 1](docs/screenshots/web11.png)

![Website screenshot 2](docs/screenshots/web12.png)

![Website screenshot 3](docs/screenshots/web13.png)

![Website screenshot 4](docs/screenshots/web14.png)

![Website screenshot 5](docs/screenshots/web15.png)

![Website screenshot 6](docs/screenshots/web16.png)

![Website screenshot 7](docs/screenshots/web17.png)

![Website screenshot 8](docs/screenshots/web18.png)

Additional screenshots are available in `docs/screenshots/`.

## Project Report

[Download the Rwanda AgroConnect Final Report](docs/Rwanda_AgroConnect_Final_Report.pdf)

## Security notes

- Never commit database passwords, API keys, or server environment files.
- The database configuration file is intended to read credentials from environment variables.
- Keep `.venv/`, Python cache files, and notebook checkpoint folders out of source control.
- Use individual accounts and role-based access when demonstrating the application.

## Limitations

- Historical prices are not live quotes and may not represent the price currently offered by a buyer.
- The forecast is experimental and has weak out-of-sample explanatory performance.
- The AI assistant can make mistakes; users should verify important agricultural advice.
- Distance-based nearest-market recommendations are not available without a reliable user location and geospatial routing data.
- The transport-cost table and related functionality are present in the database design, but transport-cost coverage was not established as part of the loaded price dataset.

## Academic project

**Project title:** Rwanda AgroConnect: An Agricultural Market Intelligence and Decision Support System
