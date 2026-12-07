
# Role-Permission Matrix

## 1. Purpose

This document defines the initial access permissions for the three
user roles described in the approved project proposal.

## 2. Permission Matrix

| System Operation | Parent/Guardian | Caregiver | Administrator/Coordinator |
|---|---|---|---|
| Register child | Yes | No | Yes |
| View child profile | Own child | Assigned children | All authorized records |
| Update child profile | Own child | No | Yes |
| View support goals | Own child | Assigned children | All |
| Manage support goals | Own child | No | Yes |
| View activity records | Own child | Assigned children | All |
| Record home activities | Own child | No | Yes |
| Record assigned activities | No | Assigned children | Yes |
| View observations | Own child | Assigned children | All |
| Record observations | Own child | Assigned children | Yes |
| Manage user accounts | No | No | Yes |
| Manage permissions | No | No | Yes |
| Maintain activity resources | No | No | Yes |
| Generate overall reports | No | No | Yes |
| View audit history | No | No | Yes |

## 3. Access Control Rules

1. Every protected operation must verify the user's authentication
   and authorization.
2. A Parent/Guardian may only access their own child's records.
3. A Caregiver may only access records of children assigned to them.
4. An Administrator/Coordinator may manage authorized system records.
5. Unauthorized operations must be rejected.
6. Important changes must be recorded in the audit history.

## 4. PostgreSQL Implementation Considerations

The permission model will be implemented using PostgreSQL database
structures and application-level authorization.

Possible database mechanisms include:

- User and role tables.
- Foreign-key relationships for caregiver assignments.
- PostgreSQL constraints for data integrity.
- PL/pgSQL functions and procedures for controlled operations.
- Triggers for audit recording.
- PostgreSQL Row-Level Security (RLS), where appropriate, for
  restricting access to individual records.

## 5. Implementation Note

This is the initial logical permission design. Exact permissions,
including whether parents may create or modify particular goals,
will be confirmed during detailed database design.

Access restrictions must not depend only on hiding buttons or screens
in the user interface.
