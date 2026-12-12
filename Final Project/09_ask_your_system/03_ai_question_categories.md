# NannyConnect Rwanda – AI Question Categories

## Purpose
This document defines the question categories supported by the NannyConnect AI assistant.

The AI assistant retrieves information only from seven approved Oracle database views. It must not modify database records or invent answers.

## 1. System Overview
- Approved view: `AI_SYSTEM_OVERVIEW`
- Example questions:
  - How many users are registered?
  - How many parents are registered?
  - How many nannies are registered?
  - How many jobs and applications exist?

## 2. Nanny Information
- Approved view: `AI_NANNY_SUMMARY`
- Example questions:
  - How many nannies are approved?
  - How many nannies are pending approval?
  - What is the average nanny experience?
  - What is the average expected salary?

## 3. Job Information
- Approved view: `AI_JOB_SUMMARY`
- Example questions:
  - How many jobs are open?
  - How many jobs are filled?
  - How many jobs are closed?
  - What is the average salary offered?

## 4. Application Information
- Approved view: `AI_APPLICATION_SUMMARY`
- Example questions:
  - How many applications were accepted?
  - How many applications are pending?
  - How many applications were rejected?
  - How many applications were shortlisted?

## 5. Employment Information
- Approved view: `AI_EMPLOYMENT_SUMMARY`
- Example questions:
  - How many active contracts exist?
  - How many contracts are completed?
  - What is the average monthly salary?

## 6. Recruitment History
- Approved view: `AI_MONTHLY_RECRUITMENTS`
- Example questions:
  - How many successful recruitments occurred each month?
  - What is the recruitment history?
  - Which month had the highest number of successful recruitments?

## 7. Childcare Services
- Approved view: `AI_SERVICE_SUMMARY`
- Example questions:
  - What childcare services are listed?
  - How many nannies provide each service?
  - Which service has the highest number of nannies?

## Security and Accuracy Rules
1. The AI must read only from the seven approved database views.
2. The AI must never execute arbitrary SQL generated from a question.
3. The AI must never insert, update or delete database records.
4. Answers must be based on actual database query results.
5. If the database does not contain the requested information, the AI must clearly say that the information is unavailable.
6. The AI must not invent figures, names or explanations.
7. The database connection must use the restricted `NANNY_AI_READER` account.