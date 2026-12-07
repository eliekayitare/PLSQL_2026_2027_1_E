
# Functional Requirements
## Autism Care and Development Support Monitoring System

## 1. Introduction

This document defines the functional requirements of the Autism Care
and Development Support Monitoring System based on the approved
project proposal.

The system will use PostgreSQL as its relational database management
system and PL/pgSQL for database programming.

## 2. User Management

**FR-01: User Registration**
The system shall allow an authorized administrator to register users.

**FR-02: User Authentication**
The system shall authenticate users before granting access to protected
system functions.

**FR-03: User Roles**
The system shall support Parent/Guardian, Caregiver/Support Worker and
System Administrator/Coordinator roles.

**FR-04: User Account Management**
The administrator shall be able to manage user accounts and permissions.

## 3. Child Profile Management

**FR-05: Child Registration**
The system shall allow a Parent/Guardian or an authorized user to
register a child.

**FR-06: Unique Child Identification**
The system shall assign or maintain a unique identification number
for every registered child.

**FR-07: Child Profile Retrieval**
Authorized users shall be able to view permitted child profile details.

**FR-08: Child Profile Updates**
Authorized users shall be able to update permitted child information.

## 4. Support Goal Management

**FR-09: Goal Creation**
The system shall allow authorized users to create individual support
goals for a registered child.

**FR-10: Goal Updates**
Authorized users shall be able to update a child's support goals.

**FR-11: Goal Retrieval**
Authorized users shall be able to view the support goals of children
they are permitted to access.

## 5. Support Activity Management

**FR-12: Activity Management**
The system shall allow authorized users to maintain support activity
records and resources.

**FR-13: Activity Recording**
The system shall allow a Parent/Guardian or assigned Caregiver to
record activities for an eligible child.

**FR-14: Activity Information**
Every activity record shall be linked to a child, an activity and
the user who recorded it.

**FR-15: Activity History**
Authorized users shall be able to retrieve recorded activities
for a particular child and selected period.

## 6. Observation Management

**FR-16: Observation Recording**
Authorized users shall be able to record observations relating to
a child's individual support goals.

**FR-17: Observation Validation**
The system shall reject observations with missing mandatory
information or invalid recording dates.

**FR-18: Observation History**
Authorized users shall be able to review observations recorded
for permitted children over time.

## 7. Assignment and Access Management

**FR-19: Caregiver Assignment**
The system shall maintain caregiver-to-child assignments.

**FR-20: Assignment Restriction**
A caregiver shall only access and record information for children
assigned to that caregiver.

**FR-21: Role-Based Access**
The system shall restrict system operations according to the
authenticated user's role and permissions.

## 8. Audit Management

**FR-22: Audit History**
The system shall record important changes to system records.

**FR-23: Audit Information**
Audit records shall identify the action, affected record, user
responsible and date/time of the action.

## 9. Reporting

**FR-24: Child Activity Report**
The system shall report support activities recorded for a particular
child.

**FR-25: Activity Completion Report**
The system shall report how many planned activities were completed
during a selected period.

**FR-26: Goal Attention Report**
The system shall identify individual support goals receiving the
most or least recorded attention.

**FR-27: Observation Trend Report**
The system shall present recorded observations relating to individual
goals over time.

**FR-28: Caregiver Participation Report**
The system shall report which caregivers recorded activities and
observations for each child.

## 10. Public Dataset Analysis

**FR-29: Dataset Processing**
The system shall support processing and analysis of the approved
RDHS 2019–2020 Persons Records dataset.

**FR-30: Population Context Analysis**
The system shall support analysis of available household and population
variables such as age, sex, education, region and residence.

**FR-31: Dataset Separation**
Population-level survey analysis shall remain separate from individual
child support records.

## 11. Error Handling and Validation

**FR-32: Business Rule Enforcement**
The system shall prevent operations that violate approved business rules.

**FR-33: Meaningful Error Messages**
The system shall provide understandable messages when an operation
is rejected.

## 12. Database Requirements

**DBR-01: Database Platform**
The system shall use PostgreSQL as its relational database management
system.

**DBR-02: Database Programming**
The system shall use PostgreSQL-supported SQL and PL/pgSQL for
database procedures, functions and triggers where appropriate.

**DBR-03: Data Integrity**
The database shall use primary keys, foreign keys, unique constraints,
check constraints and other appropriate integrity mechanisms.

**DBR-04: Database Access Control**
Database operations shall enforce appropriate authorization and
access restrictions.

**DBR-05: Auditability**
Important database changes shall be recorded in an audit history.

## 13. Scope Limitation

The system shall not diagnose autism, prescribe treatment or replace
professional assessment and care.
