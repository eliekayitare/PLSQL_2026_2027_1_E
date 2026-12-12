# NannyConnect Rwanda – AI Sample Questions and Expected Answers

## Purpose
This document contains sample questions and expected answers for testing the NannyConnect AI assistant.

The expected answers are based on the current database results retrieved through the seven approved AI views.

## 1. System Overview

**Question:** How many users are registered in NannyConnect?

**Expected answer:** There are 1,910 registered users, including 700 parents and 1,200 nannies. The system also contains 1,000 jobs, 10,000 applications and 350 employment contracts.

## 2. Nanny Information

**Question:** How many nannies have approved profiles?

**Expected answer:** 840 nanny profiles are approved, 240 are pending and 120 are rejected.

**Question:** What is the average experience of approved nannies?

**Expected answer:** The average experience of approved nannies is 7.43 years.

## 3. Job Information

**Question:** How many vacancies are currently open?

**Expected answer:** There are 450 open jobs.

**Question:** How many jobs have been filled?

**Expected answer:** 350 jobs have been filled.

**Question:** How many jobs are closed or cancelled?

**Expected answer:** There are 150 closed jobs and 50 cancelled jobs.

## 4. Application Information

**Question:** How many applications have been accepted?

**Expected answer:** There are 350 accepted applications.

**Question:** How many applications are still pending?

**Expected answer:** There are 2,550 pending applications.

**Question:** How many applications were rejected?

**Expected answer:** There are 4,550 rejected applications.

## 5. Employment Information

**Question:** How many active employment contracts exist?

**Expected answer:** There are 200 active employment contracts.

**Question:** How many contracts have been completed?

**Expected answer:** There are 100 completed contracts.

**Question:** What is the average monthly salary for active contracts?

**Expected answer:** The average monthly salary for active contracts is 113,500.

## 6. Recruitment History

**Question:** How many successful recruitments occurred in January 2026?

**Expected answer:** There were 31 successful recruitments in January 2026.

**Question:** Which months had 31 successful recruitments?

**Expected answer:** January, March, May, July, August and October 2026 each recorded 31 successful recruitments.

**Note:** December 2026 contains only one recorded recruitment so far and is a partial month.

## 7. Childcare Services

**Question:** Which service has the highest number of nannies?

**Expected answer:** Homework Assistance, Meal Preparation, Bathing and Hygiene, School Transportation, Overnight Childcare, Weekend Childcare and First Aid each have 129 nannies.

**Question:** How many nannies provide Holiday Childcare?

**Expected answer:** The database currently records zero nannies for Holiday Childcare.

## 8. Unsupported Questions

**Question:** What is the telephone number of a particular nanny?

**Expected answer:** The information is not available in the approved AI views.

**Question:** Can you register a new parent?

**Expected answer:** The AI assistant is read-only and cannot register users or modify database records.

## Testing Rules

1. Answers must be based on actual database results.
2. The AI must not invent missing information.
3. The AI must clearly identify information that is unavailable.
4. The AI must not execute modification statements.
5. Only the seven approved Oracle views may be queried.