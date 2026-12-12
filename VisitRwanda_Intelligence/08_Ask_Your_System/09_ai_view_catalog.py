
"""
VisitRwanda Intelligence
Ask Your System - Approved AI View Catalog

This catalog defines the only Oracle views that
the Ask Your System feature is allowed to query.
"""

AI_VIEW_CATALOG = {
    "AI_VISITOR_STATISTICS_V": {
        "description": "Annual visitor statistics for Rwanda.",
        "columns": [
            "VISIT_YEAR",
            "RWANDAN_RESIDENTS_NUMBER",
            "RWANDAN_RESIDENTS_PERCENT",
            "FOREIGN_RESIDENTS_NUMBER",
            "FOREIGN_RESIDENTS_PERCENT",
            "FOREIGN_VISITS_NUMBER",
            "FOREIGN_VISITS_PERCENT",
            "TOTAL_VISITORS",
        ],
    },

    "AI_PARK_VISITS_V": {
        "description": "Annual visitor numbers for Rwanda's three national parks.",
        "columns": [
            "VISIT_YEAR",
            "VOLCANOES_VISITORS",
            "AKAGERA_VISITORS",
            "NYUNGWE_VISITORS",
            "TOTAL_VISITORS",
        ],
    },

    "AI_ACCOMMODATION_CAPACITY_V": {
        "description": "Accommodation capacity by year, province, district and category.",
        "columns": [
            "CAPACITY_YEAR",
            "PROVINCE_NAME",
            "DISTRICT_NAME",
            "CATEGORY",
            "CAPACITY_VALUE",
        ],
    },

    "AI_GORILLA_STATISTICS_V": {
        "description": "Mountain gorilla statistics and recorded metrics by year.",
        "columns": [
            "STATISTICS_YEAR",
            "METRIC_NAME",
            "METRIC_DESCRIPTION",
            "METRIC_VALUE",
        ],
    },

    "AI_TOURISM_INVESTMENT_V": {
        "description": "Tourism investment registration and planned jobs by year.",
        "columns": [
            "INVESTMENT_YEAR",
            "INVESTMENT_REGISTRATION_USD",
            "JOBS_TO_CREATE",
        ],
    },

    "AI_ESTABLISHMENT_SUMMARY_V": {
        "description": "Tourism establishment summaries by province and district.",
        "columns": [
            "PROVINCE_NAME",
            "DISTRICT_NAME",
            "ESTABLISHMENT_COUNT",
            "TOTAL_RECORDED_STAFF",
            "AVERAGE_STAFF_PER_ESTABLISHMENT",
            "EARLIEST_START_YEAR",
            "LATEST_START_YEAR",
        ],
    },
}

# Only these views are approved for Ask Your System.
ALLOWED_AI_VIEWS = frozenset(AI_VIEW_CATALOG.keys())


if __name__ == "__main__":
    print("VISITRWANDA INTELLIGENCE - AI VIEW CATALOG")
    print("=" * 50)

    for view_name, details in AI_VIEW_CATALOG.items():
        print(f"\nView: {view_name}")
        print(f"Description: {details['description']}")
        print(f"Columns: {', '.join(details['columns'])}")

    print("\n" + "=" * 50)
    print(f"Approved views: {len(ALLOWED_AI_VIEWS)}")
