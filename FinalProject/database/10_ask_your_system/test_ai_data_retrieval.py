
import pandas as pd

from ai_data_retrieval import (
    AI_VIEW_MAPPING,
    retrieve_view_data
)

# ---------------------------------------------------------
# RECBMS - AI DATA RETRIEVAL TEST
# Purpose: Verify access to all eight approved AI views.
# ---------------------------------------------------------

print("=" * 65)
print("RECBMS - AI DATA RETRIEVAL TEST")
print("=" * 65)

test_results = []

for category, view_name in AI_VIEW_MAPPING.items():

    try:

        records = retrieve_view_data(category)

        test_results.append({
            "Category": category,
            "AI View": view_name,
            "Retrieved Records": len(records),
            "Status": "SUCCESS"
        })

        print(f"\nCategory: {category}")
        print(f"View: {view_name}")
        print(f"Records retrieved: {len(records)}")
        print("Status: SUCCESS")

        # Display a sample record when available.
        if records:
            print("Sample record:")
            print(records[0])

    except Exception as error:

        test_results.append({
            "Category": category,
            "AI View": view_name,
            "Retrieved Records": 0,
            "Status": "FAILED"
        })

        print(f"\nCategory: {category}")
        print(f"View: {view_name}")
        print("Status: FAILED")
        print(f"Error: {error}")


# ---------------------------------------------------------
# DISPLAY FINAL TEST SUMMARY
# ---------------------------------------------------------

print("\n" + "=" * 65)
print("AI DATA RETRIEVAL TEST SUMMARY")
print("=" * 65)

results_df = pd.DataFrame(test_results)

print(results_df.to_string(index=False))

successful_tests = sum(
    result["Status"] == "SUCCESS"
    for result in test_results
)

print(
    f"\nSuccessful tests: {successful_tests}/"
    f"{len(AI_VIEW_MAPPING)}"
)

if successful_tests == len(AI_VIEW_MAPPING):
    print("RESULT: ALL EIGHT AI VIEWS PASSED.")
else:
    print("RESULT: SOME AI VIEW TESTS FAILED.")
