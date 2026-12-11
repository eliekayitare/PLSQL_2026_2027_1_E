
# System Testing Report

## Project
Transport, Fleet and Cargo Management System

## Testing Environment
- Backend: Python Flask
- Database: Oracle Database
- Database Connector: python-oracledb
- Frontend: HTML, CSS and JavaScript
- Visualization: Chart.js

## Test Cases

| Test ID | Test Description | Expected Result | Actual Result | Status |
|---|---|---|---|---|
| TC-01 | Open dashboard | Dashboard loads | Pending | Pending |
| TC-02 | Test database connection | Connected | Connected | Pass |
| TC-03 | Retrieve trip statistics | 50 trips | 50 trips | Pass |
| TC-04 | Retrieve capacity warnings | 5 warnings | 5 warnings | Pass |
| TC-05 | Retrieve fuel statistics | 1,880 liters | 1,880 liters | Pass |
| TC-06 | Retrieve trip costs | 3,304 | 3,304 | Pass |
| TC-07 | Retrieve invoice statistics | 13,508 outstanding | 13,508 outstanding | Pass |
| TC-08 | Retrieve delayed trips | 0 delayed trips | 0 delayed trips | Pass |
| TC-09 | Refresh dashboard | Analytics reload | Pending | Pending |
| TC-10 | Database failure handling | Error handled safely | Pending | Pending |

## Testing Conclusion

The database integration and operational analytics API
endpoints were tested individually. The dashboard and
remaining error-handling tests require final verification.
