/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Create the APP_ROLE_PERMISSIONS relationship table
*/

CREATE TABLE app_role_permissions (
    role_id NUMBER NOT NULL,
    permission_id NUMBER NOT NULL,
    granted_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    granted_by NUMBER,

    CONSTRAINT pk_app_role_permissions
        PRIMARY KEY (role_id, permission_id),

    CONSTRAINT fk_role_permissions_role
        FOREIGN KEY (role_id)
        REFERENCES app_roles(role_id),

    CONSTRAINT fk_role_permissions_permission
        FOREIGN KEY (permission_id)
        REFERENCES app_permissions(permission_id),

    CONSTRAINT fk_role_permissions_granted_by
        FOREIGN KEY (granted_by)
        REFERENCES app_users(user_id)
);