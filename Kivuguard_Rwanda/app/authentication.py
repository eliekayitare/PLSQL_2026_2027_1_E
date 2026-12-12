import streamlit as st
import time
from database import get_connection


def login(username, password):

    connection = None

    try:
        start = time.time()

        print("1. Connecting to Oracle...", flush=True)

        connection = get_connection()

        print("2. Oracle connected", flush=True)

        with connection.cursor() as cursor:

            print("3. Verifying password...", flush=True)

            cursor.callproc(
                "KIVUGUARD.PKG_SECURITY.LOGIN",
                [username, password]
            )

            print("4. Password verified", flush=True)

            role = cursor.callfunc(
                "KIVUGUARD.PKG_SECURITY.GET_CURRENT_ROLE",
                str
            )

            user_id = cursor.callfunc(
                "KIVUGUARD.PKG_SECURITY.GET_CURRENT_USER_ID",
                int
            )

            print("5. User role:", role, flush=True)

        st.session_state["connection"] = connection
        st.session_state["authenticated"] = True
        st.session_state["username"] = username
        st.session_state["role"] = role
        st.session_state["user_id"] = user_id

        print("6. Login successful", flush=True)
        print("Login duration:", time.time() - start, flush=True)

        return True

    except Exception as error:

        print("LOGIN ERROR:", error, flush=True)

        if connection is not None:
            connection.close()

        return False


def logout():

    connection = st.session_state.get("connection")

    if connection is not None:
        try:
            with connection.cursor() as cursor:
                cursor.callproc(
                    "KIVUGUARD.PKG_SECURITY.LOGOUT"
                )
        except Exception as error:
            print("LOGOUT ERROR:", error)
        finally:
            connection.close()

    st.session_state.clear()
    st.rerun()