# NTAIMS Machine Learning and Oracle Integration

## 1. Overview

NTAIMS uses machine learning to classify network traffic records from the CIC-IDS2017 Wednesday dataset.

Two supervised machine learning models were developed and evaluated:

- Random Forest Classifier
- Decision Tree Classifier

Both models were trained and evaluated using the same dataset split. Random Forest was selected for integration with the Oracle database because it achieved stronger macro precision, recall, and F1-score.

## 2. Dataset Preparation

The processed Wednesday dataset contained 692,703 records and 77 numerical features.

Data preparation identified 1,297 records with missing values. These records were excluded from model training and evaluation.

The resulting dataset contained 691,406 records.

The data was divided into:
- Training records: 553,124
- Testing records: 138,282

The split used an 80% training and 20% testing ratio, with stratification to preserve class distribution.

## 3. Model Development and Evaluation

Two models were trained using Scikit-learn.

| Evaluation Metric | Random Forest | Decision Tree |
|---|---:|---:|
| Accuracy | 99.9364% | 99.9407% |
| Macro Precision | 99.6431% | 99.5580% |
| Macro Recall | 99.6499% | 99.5387% |
| Macro F1-score | 99.6465% | 99.5483% |

Although Decision Tree achieved slightly higher accuracy, Random Forest achieved stronger macro precision, recall, and F1-score.

Random Forest was therefore selected as the deployment model.

Decision Tree was retained as a comparison model and was not discarded.

## 4. Random Forest Registration

The selected Random Forest model was registered in the Oracle `ML_MODELS` table.

Registration details:

- Model ID: 1
- Model Name: Random Forest
- Version: 1.0
- Status: DEVELOPMENT
- Accuracy: 0.999364
- Precision: 0.996431
- Recall: 0.996499
- F1-score: 0.996465

The trained model was also saved as `random_forest_model.joblib` in the project's `ml` directory.

## 5. Python–Oracle Integration

The Python application connected to the NTAIMS Oracle schema using the Python Oracle database driver.

Before generating predictions, the 77 Python model features were compared with the 77 corresponding Oracle traffic features. Their names and order were verified to match after normalization.

Five actual Oracle traffic records were used for an initial prediction test. The test succeeded.

The Random Forest model then processed all 691,406 accepted traffic records from batch 1.

Predictions were inserted into the Oracle `PREDICTIONS` table in batches of 10,000 records, with the final batch containing 1,406 records.

Each prediction was associated with:
- Its original `TRAFFIC_ID`
- The registered `MODEL_ID`
- The predicted traffic category
- The prediction confidence score
- The prediction timestamp

## 6. Prediction Verification

An independent Oracle query verified the integration.

| Verification | Result |
|---|---:|
| Total predictions | 691,406 |
| Unique traffic records | 691,406 |
| Models used | 1 |
| Minimum confidence | 0.39 |
| Maximum confidence | 1.00 |

The predicted traffic categories were:

| Predicted Category | Records |
|---|---:|
| BENIGN | 439,503 |
| DoS Hulk | 230,284 |
| DoS GoldenEye | 10,309 |
| DoS slowloris | 5,799 |
| DoS Slowhttptest | 5,500 |
| Heartbleed | 11 |
| **Total** | **691,406** |

## 7. Prediction Agreement Analysis

The predictions were compared with the actual labels stored in `TRAFFIC_RECORDS`.

| Measurement | Result |
|---|---:|
| Total compared records | 691,406 |
| Matching predictions | 691,156 |
| Different predictions | 250 |
| Overall agreement | 99.9638% |

This agreement measures predictions against actual labels across the complete dataset. It is not an independent estimate of model accuracy because the model was trained on 80% of the same dataset.

The held-out test results in Section 3 remain the appropriate model evaluation results.

## 8. Conclusion

NTAIMS successfully connects Python-based machine learning with its Oracle database.

Both Random Forest and Decision Tree were developed and evaluated. Random Forest was selected for deployment and successfully generated predictions for all 691,406 accepted network traffic records.

The predictions were stored in Oracle and independently verified.

This integration connects the machine learning component with the database component, allowing NTAIMS to retain and use traffic classification results within its database environment.

## 9. Limitations

- The machine learning analysis currently focuses on the Wednesday CIC-IDS2017 dataset.
- Heartbleed has very few records, limiting the reliability of its evaluation.
- Agreement measured across the full dataset is not an independent measure of model performance.
- Performance on other datasets and real-world network traffic requires further testing.
