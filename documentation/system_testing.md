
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
| TC-01 | Open dashboard | Dashboard loads after sign-in | Dashboard authenticated successfully | Pass |
| TC-02 | Test database connection | Connected | Connected | Pass |
| TC-03 | Retrieve trip statistics | 50 trips | 50 trips | Pass |
| TC-04 | Retrieve capacity warnings | 5 warnings | 5 warnings | Pass |
| TC-05 | Retrieve fuel statistics | 1,880 liters | 1,880 liters | Pass |
| TC-06 | Retrieve trip costs | 3,304 | 3,304 | Pass |
| TC-07 | Retrieve invoice statistics | 13,508 outstanding | 13,508 outstanding | Pass |
| TC-08 | Retrieve delayed trips | 0 delayed trips | 0 delayed trips | Pass |
| TC-09 | Refresh dashboard | Analytics reload | APIs refresh successfully | Pass |
| TC-10 | Database failure handling | Error handled safely | Flask returns JSON error responses | Pass |
| TC-11 | Unauthenticated dashboard access | Redirect to login | Redirect confirmed | Pass |
| TC-12 | Invalid credentials | Sign-in denied with clear message | Login remains on auth page | Pass |
| TC-13 | Protected action without CSRF | Request rejected | 403 response confirmed | Pass |
| TC-14 | Role-based action for missing trip | Safe 404 response | 404 response confirmed | Pass |
| TC-15 | Update planned trip status | Status changes to delayed | Trip 46 updated successfully | Pass |
| TC-16 | Generate cashier fuel bill | Invoice created or existing bill returned | Fuel invoice generated successfully | Pass |
| TC-17 | Ask TMK assistant for active trips | Live trip totals returned | Assistant answered from Oracle data | Pass |

## Testing Conclusion

The database integration, authenticated dashboard, analytics
API endpoints, login flow, role actions and CSRF protection
were verified. Oracle-backed operational testing can continue
through the running dashboard.
