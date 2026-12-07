# Project Charter

## 1. Project Title

Autism Care and Development Support Monitoring System

## 2. Project Purpose

The purpose of this project is to develop a structured database system
that supports parents, guardians and authorized caregivers in recording
and monitoring support activities for autistic children.

The system will help users organize information about individual
support goals, completed activities and observations. It will provide
reports that support communication and review of recorded progress.

The system complements professional care and does not replace
professional assessment, diagnosis or treatment.

## 3. Problem Statement

Parents and caregivers may experience difficulties organizing daily
support activities, maintaining consistent records, monitoring changes
over time and sharing information between home and care centers.

The proposed system addresses these challenges by providing a
centralized and controlled environment for recording and reviewing
support information.

## 4. Project Objectives

- Register and maintain child profiles.
- Manage individual support goals.
- Record planned and completed support activities.
- Record dated observations.
- Control access according to user roles and permissions.
- Restrict caregivers to children assigned to them.
- Maintain audit history for important changes.
- Generate reports about activities, goals, observations and caregiver
  participation.
- Analyze general household and population patterns using the approved
  public dataset.

## 5. Intended Users

### Parent/Guardian
Registers a child, views support goals, records home activities and
observations, and reviews progress reports.

### Caregiver/Support Worker
Views assigned children, records completed activities, adds observations
and updates activity records.

### System Administrator/Coordinator
Manages user accounts and permissions, maintains activity and resource
records, and generates overall reports.

## 6. Approved Public Dataset

Dataset: Rwanda Demographic and Health Survey (RDHS) 2019–2020 —
Persons Records (RWPR81FL).

Source: National Institute of Statistics of Rwanda.

Size stated in the approved proposal: 55,920 records and 581 variables.

The dataset provides household and population characteristics such as
age, sex, education, region and place of residence.

It is intended for general population and household context analysis.
It is not autism-specific and must not be used to identify autistic
children or make clinical conclusions.

Source:
https://microdatabk.statistics.gov.rw/catalog/98/data-dictionary/F8

## 7. Core Business Rules

1. Every child record must have a unique child identification number.
2. A child must be registered before activities or observations can be
   recorded for that child.
3. Only authorized users may view or update a child's records.
4. A caregiver may record observations only for children assigned to
   that caregiver.
5. Every recorded activity must be linked to a child, an activity and
   the user who recorded it.
6. Every observation must have a valid recording date and must not be
   saved with missing mandatory information.
7. Changes to important records must be recorded in an audit history,
   including who made the change and when.

## 8. Expected System Questions and Reports

The system should help answer:

- Which support activities have been recorded for a particular child?
- How many planned activities were completed during a selected period?
- Which individual support goals have received the most or least
  recorded attention?
- How have observations relating to a child's individual goals changed
  over time?
- Which caregivers have recorded activities and observations for each
  child?
- What patterns can be observed in the public household and population
  dataset by age, sex, education, region and residence?

## 9. Scope and Limitations

The system will manage support records and reporting. It will not
diagnose autism, prescribe treatment or replace professional care.

The public dataset will be analyzed separately from individual child
records. It will not be treated as a source of clinical information
about children registered in the application.

Synthetic records will be used for development and testing.

## 10. Development Approach

Development will proceed through documented milestones:

1. Project initialization and requirements.
2. System analysis and architecture.
3. Database design and ER diagram.
4. Oracle schema implementation.
5. PL/SQL business rules and access control.
6. Audit mechanisms and triggers.
7. Dataset staging and processing.
8. Reports and analytical queries.
9. Testing and integration.
10. Documentation and demonstration preparation.