# Autism Care and Development Support Monitoring System

## Project Overview

The Autism Care and Development Support Monitoring System is a database
project designed to help parents, guardians and authorized caregivers
organize and monitor support activities for autistic children.

The system will provide a structured way to maintain child profiles,
individual support goals, completed activities and observations.
It will also generate reports that help caregivers review recorded
activities and monitor changes over time.

The system is intended to complement professional care. It will not
diagnose autism, replace specialists or promise a cure.

## Problem Statement

Parents and caregivers may face challenges organizing daily support
activities, keeping records of a child's individual goals, monitoring
changes over time and sharing information between home and care centers.
Access to specialized support may also be expensive or difficult for
some families.

## Main Objectives

- Maintain child profiles and individual support goals.
- Record support activities and observations.
- Support coordination between parents and authorized caregivers.
- Monitor recorded activities and changes over time.
- Generate useful reports for caregivers and coordinators.
- Analyze relevant household and population patterns using the approved
  public dataset.

## User Roles

1. Parent/Guardian
2. Caregiver/Support Worker
3. System Administrator/Coordinator

## Public Dataset

**Rwanda Demographic and Health Survey (RDHS) 2019–2020 — Persons
Records (RWPR81FL)**

- Source: National Institute of Statistics of Rwanda
- Records: 55,920
- Variables: 581
- Dataset purpose: General household and population context analysis.

The dataset is not autism-specific and will not be used to identify
autistic children or make clinical conclusions.

Dataset source:
https://microdatabk.statistics.gov.rw/catalog/98/data-dictionary/F8

## Project Scope

The project will be developed in phases, beginning with requirements,
system design and database development, followed by business rules,
data processing, reporting, testing and integration.

## Development Principles

- Enforce business rules in the database layer.
- Apply role-based access control.
- Maintain audit history for important changes.
- Validate data before storing it.
- Use synthetic child records during development and testing.
- Document implementation decisions and testing evidence.

## Project Status

**Current milestone:** Commit 01 — Project initialization and charter.

Further implementation details will be documented as development
progresses.

## Approved Proposal

See `docs/proposal/approved-proposal.pdf`.