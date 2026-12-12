# Phase 07: Prediction and AI Findings

## 1. Objective

The objective of this phase is to predict future annual visitor demand in Rwanda. The prediction helps tourism businesses prepare their resources and business plans based on expected visitor demand.

## 2. Historical Dataset

- Source table: `VISITOR_STATISTICS`
- Validated source dataset: `STG_VISITORS_NATIONALITY`
- Historical period: 2008–2024
- Number of historical records: 17
- Missing visitor counts: 0
- Negative visitor counts: 0

The existing `PR_VALIDATE_PREDICTION_DATASET` procedure was used to check the latest data-load status. This validates the load status and record count, not every individual historical row.

## 3. Prediction Methods

Two prediction methods were compared:

1. **Three-Year Moving Average:** Uses visitor counts from the previous three years to estimate the next year.
2. **Linear Regression:** Uses the historical relationship between year and visitor numbers to estimate future demand.

Historical predictions were evaluated for 2011–2024 using only data available before each predicted year.

## 4. Prediction Accuracy Comparison

Accuracy was measured using Mean Absolute Error (MAE). A lower MAE indicates better prediction accuracy.

| Prediction Method | MAE |
|---|---:|
| Three-Year Moving Average | 28,257.31 |
| Linear Regression | 20,337.42 |

**Selected method: Linear Regression**

Linear Regression achieved the lower MAE and was selected for the future visitor-demand forecast.

## 5. Forecast Results

Using historical data from 2008–2024, Linear Regression produced these projections:

| Year | Predicted Visitors |
|---|---:|
| 2025 | 121,182 |
| 2026 | 126,043 |
| 2027 | 130,903 |

The main future forecast is 130,903 visitors for 2027.

The 2025 and 2026 figures are model projections, not actual visitor counts. Actual figures for those years were not available in the database used for this model.

## 6. Tourism Demand Warning

The system compared the 2027 forecast with the latest actual visitor count available in the database.

- Latest actual year: 2024
- Actual visitors in 2024: 150,525
- Predicted visitors in 2027: 130,903
- Difference: -19,622 visitors
- Projected change: -13.04%

**System warning: DEMAND DECLINE WARNING - REVIEW BUSINESS PLANS**

This warning informs tourism businesses that the model projects lower annual visitor demand compared with the latest available actual figure.

## 7. Implementation in Oracle

The stored procedure `PR_GENERATE_DEMAND_WARNING` was created.

It:

1. Checks the user's `REVIEW_PREDICTIONS` permission.
2. Validates the historical dataset using the existing validation procedure.
3. Retrieves the latest actual visitor count.
4. Calculates the Linear Regression forecast.
5. Calculates the visitor difference and percentage change.
6. Generates a demand increase, decline, or stable-demand warning.

The procedure compiled successfully and was verified as VALID. Permission-based execution testing is still pending.

## 8. Limitations

- The available visitor statistics are annual, so this model predicts annual demand rather than quarterly demand.
- The model uses historical data from 2008–2024.
- Actual visitor counts for 2025 and 2026 were unavailable in the database used for the forecast.
- The 2020 visitor decline may influence the regression trend.
- Predictions are estimates and are not guaranteed actual visitor numbers.
- The warning compares the 2027 projection with the latest available actual year, 2024.

## 9. Conclusion

The project successfully compared two prediction methods and selected Linear Regression because it achieved a lower Mean Absolute Error.

The selected model estimates 130,903 visitors for 2027. Compared with the 2024 actual visitor count, this represents a projected decline of 13.04%.

The Oracle stored procedure converts this prediction into a demand warning that can help tourism businesses review their plans and prepare for possible changes in visitor demand.