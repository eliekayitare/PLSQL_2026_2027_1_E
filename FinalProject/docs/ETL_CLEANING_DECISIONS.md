# NTAIMS ETL Cleaning Decisions

## 1. Dataset processing

The Wednesday CIC-IDS2017 dataset contained 692,703 traffic records.

The ETL process produced the following results:

| Processing result | Records |
|---|---:|
| Total staged records | 692,703 |
| Accepted records | 691,406 |
| Rejected records | 1,297 |

## 2. Investigation of rejected records

Investigation showed that all 1,297 rejected records had:

- Flow Duration equal to zero.
- Invalid `FLOW_BYTES_PER_S` values (`Infinity` or `NaN`).
- Invalid `FLOW_PACKETS_PER_S` values (`Infinity`).
- A populated actual label.

No rejected records had missing labels.

## 3. Cleaning decision

The ETL process rejects records containing invalid numeric measurements rather than inserting non-finite values into the clean warehouse.

We decided to preserve this behavior for the current project dataset. The rejected records remain in `STAGING_TRAFFIC`, together with their rejection reasons.

We did not modify the completed ETL results or reload the dataset.

## 4. Reason for the decision

This approach protects the integrity of the warehouse, preserves the original records for investigation, and maintains traceability between accepted and rejected data.

The rejected records are not deleted. They remain available for future investigation and possible processing under a separately defined cleaning policy.