/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Create the APP_USER_ROLES relationship table
*/

CREATE TABLE app_user_roles (
    user_id NUMBER NOT NULL,
    role_id NUMBER NOT NULL,
    assigned_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    assigned_by NUMBER,

    CONSTRAINT pk_app_user_roles
        PRIMARY KEY (user_id, role_id),

    CONSTRAINT fk_user_roles_user
        FOREIGN KEY (user_id)
        REFERENCES app_users(user_id),

    CONSTRAINT fk_user_roles_role
        FOREIGN KEY (role_id)
        REFERENCES app_roles(role_id),

    CONSTRAINT fk_user_roles_assigned_by
        FOREIGN KEY (assigned_by)
        REFERENCES app_users(user_id)
);