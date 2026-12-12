import streamlit as st
from datetime import datetime, date, timedelta


def execute_operation(procedure, parameters=None):

    connection = st.session_state.connection

    try:
        with connection.cursor() as cursor:

            cursor.callproc(
                f"KIVUGUARD.{procedure}",
                parameters or []
            )

        connection.commit()
        st.success("Operation completed successfully.")

    except Exception as error:

        connection.rollback()
        st.error(str(error))


def number(label, key=None):

    return int(st.number_input(
        label,
        min_value=1,
        step=1,
        key=key
    ))


def fishing_operations():

    st.title("🎣 Fishing Operations")

    role = st.session_state.role

    if role == "FISHERMAN":

        action = st.selectbox("Select Operation", [
            "Register Fisherman",
            "Register Boat",
            "Apply for Licence",
            "Request Fishing Trip",
            "Cancel Fishing Trip",
            "Record Catch"
        ])

        with st.form("fishing_form"):

            if action == "Register Fisherman":

                if st.form_submit_button("Register"):

                    execute_operation(
                        "PKG_FISHING_OPERATIONS.REGISTER_FISHERMAN"
                    )

            elif action == "Register Boat":

                registration = st.text_input("Registration Number")
                name = st.text_input("Boat Name")
                boat_type = st.selectbox(
                    "Boat Type",
                    ["Traditional", "Motorized"]
                )

                capacity = number("Capacity")

                if st.form_submit_button("Register Boat"):

                    execute_operation(
                        "PKG_FISHING_OPERATIONS.REGISTER_BOAT",
                        [registration, name, boat_type, capacity]
                    )

            elif action == "Apply for Licence":

                licence = st.text_input("Licence Number")
                issue = st.date_input("Issue Date")

                expiry = st.date_input(
                    "Expiry Date",
                    value=date.today() + timedelta(days=365)
                )

                if st.form_submit_button("Submit Application"):

                    execute_operation(
                        "PKG_FISHING_OPERATIONS.APPLY_LICENSE",
                        [
                            licence,
                            datetime.combine(issue, datetime.min.time()),
                            datetime.combine(expiry, datetime.min.time())
                        ]
                    )

            elif action == "Request Fishing Trip":

                boat = number("Boat ID")
                licence = number("Licence ID")
                zone = number("Zone ID")

                departure_date = st.date_input("Departure Date")
                departure_time = st.time_input("Departure Time")

                return_date = st.date_input("Expected Return Date")
                return_time = st.time_input("Expected Return Time")

                if st.form_submit_button("Request Trip"):

                    execute_operation(
                        "PKG_TRIP_MANAGEMENT.REQUEST_TRIP",
                        [
                            boat,
                            licence,
                            zone,
                            datetime.combine(
                                departure_date,
                                departure_time
                            ),
                            datetime.combine(
                                return_date,
                                return_time
                            )
                        ]
                    )

            elif action == "Cancel Fishing Trip":

                trip = number("Trip ID")

                if st.form_submit_button("Cancel Trip"):

                    execute_operation(
                        "PKG_TRIP_MANAGEMENT.CANCEL_TRIP",
                        [trip]
                    )

            elif action == "Record Catch":

                trip = number("Trip ID")
                species = number("Species ID")

                weight = st.number_input(
                    "Catch Weight (kg)",
                    min_value=0.01
                )

                if st.form_submit_button("Record Catch"):

                    execute_operation(
                        "PKG_CATCH_MANAGEMENT.RECORD_CATCH",
                        [trip, species, weight]
                    )

    elif role == "OFFICER":

        action = st.selectbox("Select Operation", [
            "Approve Licence",
            "Approve Trip",
            "Reject Trip"
        ])

        with st.form("officer_fishing_form"):

            record_id = number("Record ID")

            if st.form_submit_button("Submit Decision"):

                procedures = {
                    "Approve Licence":
                        "PKG_FISHING_OPERATIONS.APPROVE_LICENSE",

                    "Approve Trip":
                        "PKG_TRIP_MANAGEMENT.APPROVE_TRIP",

                    "Reject Trip":
                        "PKG_TRIP_MANAGEMENT.REJECT_TRIP"
                }

                execute_operation(
                    procedures[action],
                    [record_id]
                )

        st.info(
            "Trip approval remains subject to database "
            "validation and verified safety information."
        )

    else:

        st.info(
            "Fishing operations are performed by "
            "fishermen and fisheries officers."
        )


def enforcement_operations():

    st.title("🛡️ Enforcement Operations")

    role = st.session_state.role

    if role == "FISHERMAN":

        with st.form("report_violation"):

            zone = number("Zone ID")

            violation = st.selectbox(
                "Violation Type",
                [1, 2, 3, 4, 5, 6],
                format_func=lambda x: {
                    1: "Fishing without valid licence",
                    2: "Prohibited fishing nets",
                    3: "Unregistered boat",
                    4: "Exceeding quota",
                    5: "Fishing during suspension",
                    6: "Fishing in restricted zones"
                }[x]
            )

            suspect = st.number_input(
                "Suspect Fisherman ID (0 if unknown)",
                min_value=0,
                step=1
            )

            description = st.text_area("Incident Description")

            if st.form_submit_button("Submit Report"):

                execute_operation(
                    "PKG_ENFORCEMENT.REPORT_VIOLATION",
                    [
                        zone,
                        violation,
                        int(suspect) or None,
                        "DEMO ONLY: " + description
                    ]
                )

    elif role == "OFFICER":

        action = st.selectbox("Select Operation", [
            "Investigate Report",
            "Record Inspection",
            "Decide Report",
            "Issue Penalty"
        ])

        with st.form("enforcement_officer"):

            report = number("Report ID")

            if action == "Investigate Report":

                if st.form_submit_button("Start Investigation"):

                    execute_operation(
                        "PKG_ENFORCEMENT.INVESTIGATE_REPORT",
                        [report]
                    )

            elif action == "Record Inspection":

                boat = st.number_input(
                    "Boat ID (0 if unknown)",
                    min_value=0,
                    step=1
                )

                findings = st.text_area("Inspection Findings")

                result = st.selectbox("Inspection Result", [
                    "COMPLIANT",
                    "NON_COMPLIANT",
                    "INCONCLUSIVE"
                ])

                if st.form_submit_button("Save Inspection"):

                    execute_operation(
                        "PKG_ENFORCEMENT.RECORD_INSPECTION",
                        [
                            report,
                            int(boat) or None,
                            "DEMO ONLY: " + findings,
                            result
                        ]
                    )

            elif action == "Decide Report":

                decision = st.selectbox("Decision", [
                    "CONFIRMED",
                    "DISMISSED"
                ])

                if st.form_submit_button("Submit Decision"):

                    execute_operation(
                        "PKG_ENFORCEMENT.DECIDE_REPORT",
                        [report, decision]
                    )

            elif action == "Issue Penalty":

                penalty_type = st.selectbox(
                    "Demonstration Penalty Type",
                    ["DEMO_FINE", "DEMO_WARNING"]
                )

                amount = st.number_input(
                    "Demonstration Amount (RWF)",
                    min_value=0.0
                )

                if st.form_submit_button("Issue Penalty"):

                    execute_operation(
                        "PKG_ENFORCEMENT.ISSUE_PENALTY",
                        [report, penalty_type, amount]
                    )

    elif role == "ADMIN":

        with st.form("review_penalty"):

            penalty = number("Penalty ID")

            decision = st.selectbox("Decision", [
                "APPROVED",
                "CANCELLED"
            ])

            if st.form_submit_button("Review Penalty"):

                execute_operation(
                    "PKG_ENFORCEMENT.REVIEW_PENALTY",
                    [penalty, decision]
                )


def emergency_management():

    st.title("🚨 Emergency Management")

    role = st.session_state.role

    if role == "FISHERMAN":

        with st.form("emergency_report"):

            trip = st.number_input(
                "Trip ID (0 if unavailable)",
                min_value=0,
                step=1
            )

            zone = number("Zone ID")

            emergency_type = st.selectbox(
                "Emergency Type",
                [
                    "DEMO_ENGINE_FAILURE",
                    "DEMO_BOAT_DAMAGE",
                    "DEMO_MEDICAL_EMERGENCY",
                    "DEMO_SEVERE_WEATHER",
                    "DEMO_OTHER"
                ]
            )

            description = st.text_area("Describe Emergency")

            if st.form_submit_button("Submit Demo Emergency"):

                execute_operation(
                    "PKG_EMERGENCY_MANAGEMENT.REPORT_EMERGENCY",
                    [
                        int(trip) or None,
                        zone,
                        emergency_type,
                        "DEMO ONLY: " + description,
                        None,
                        None
                    ]
                )

    elif role == "OFFICER":

        with st.form("emergency_response"):

            emergency = number("Emergency ID")

            action = st.selectbox("Action", [
                "Respond to Emergency",
                "Resolve Emergency"
            ])

            if st.form_submit_button("Submit Action"):

                procedure = (
                    "PKG_EMERGENCY_MANAGEMENT.RESPOND_EMERGENCY"
                    if action == "Respond to Emergency"
                    else
                    "PKG_EMERGENCY_MANAGEMENT.RESOLVE_EMERGENCY"
                )

                execute_operation(
                    procedure,
                    [emergency]
                )

    else:

        st.info(
            "Emergency response operations are "
            "assigned to fisheries officers."
        )