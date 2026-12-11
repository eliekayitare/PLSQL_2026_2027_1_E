from ai_assistant import answer_question
from ai_router import question_intent, question_kind, route_question
from ai_validation import validate_answer


def test_analytical_phrasings_take_precedence_over_numeric_words():
    questions = [
        ("What do the differences in alcohol consumption between male and female respondents suggest?", "demographic"),
        ("What does Rwanda's historical alcohol consumption trend suggest about the need for monitoring?", "history"),
        ("Why was Linear Regression selected instead of Moving Average?", "prediction"),
        ("How should district officers interpret high sample percentages?", "district"),
        ("What should public health authorities consider when responding to the current alerts?", "alert"),
    ]
    for question, topic in questions:
        assert route_question(question) == topic
        assert question_intent(question) == "analytical"


def test_exact_questions_remain_numerical():
    assert question_intent("How many open alerts currently exist?") == "numerical"
    assert question_intent("What is Gasabo's sample percentage?") == "numerical"
    assert question_intent("Which prediction model was selected?") == "numerical"


def test_analytical_question_invokes_model(monkeypatch):
    evidence = {"topic": "alert", "source_views": ["VW_RW_AI_ALERT_SUMMARY"], "rows": {"alert": [["DISTRICT", "OPEN", 11]]}}
    called = {"value": False}

    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)

    def fake_generate(prompt):
        called["value"] = True
        return "Review the current aggregate alert counts and verify the underlying conditions before deciding on follow-up.", None, {"test": True}

    monkeypatch.setattr("ai_assistant.generate", fake_generate)
    result = answer_question("What should public health authorities consider when responding to the current alerts?")
    assert called["value"] is True
    assert result["generated_by"] == "ollama"
    assert result["intent"] == "analytical"


def test_numerical_question_skips_model(monkeypatch):
    evidence = {"topic": "alert", "source_views": ["VW_RW_AI_ALERT_SUMMARY"], "rows": {"alert": [["DISTRICT", "OPEN", 11]]}}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    monkeypatch.setattr("ai_assistant.generate", lambda prompt: (_ for _ in ()).throw(AssertionError("model should not be called")))
    result = answer_question("How many open alerts currently exist?")
    assert result["generated_by"] == "deterministic"
    assert result["intent"] == "numerical"


def test_length_terminated_ollama_response_uses_fallback(monkeypatch):
    evidence = {"topic": "alert", "source_views": ["VW_RW_AI_ALERT_SUMMARY"], "rows": {"alert": [["DISTRICT", "OPEN", 11]]}}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    monkeypatch.setattr("ai_assistant.generate", lambda prompt: (None, "Ollama reached its output limit before completing the answer.", {"done_reason": "length", "eval_count": 40}))
    result = answer_question("What should public health authorities consider when responding to the current alerts?")
    assert result["generated_by"] == "deterministic"
    assert "output limit" in result["limitations"][0]


def test_prediction_comparison_is_database_generated_and_uses_metric_columns(monkeypatch):
    evidence = {"topic": "prediction", "source_views": ["VW_RW_AI_FORECASTS"], "rows": {"prediction": [
        [2025, "Linear Regression", 3.2, 0.4, 0.6, "Y"],
        [2025, "Moving Average", 3.1, 0.8, 1.0, "N"],
    ]}}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    monkeypatch.setattr("ai_assistant.generate", lambda prompt: (_ for _ in ()).throw(AssertionError("factual comparison must not use model")))
    result = answer_question("Why was Linear Regression selected instead of Moving Average?")
    assert result["generated_by"] == "deterministic"
    assert "predicted value 3.2" in result["answer"]
    assert "MAE 0.4" in result["answer"]
    assert "RMSE 0.6" in result["answer"]


def test_prediction_validation_rejects_predicted_value_used_as_mae():
    evidence = {"topic": "prediction", "rows": {"prediction": [[2025, "Linear Regression", 3.2, 0.4, 0.6, "Y"], [2025, "Moving Average", 3.1, 0.8, 1.0, "N"]]}}
    assert not validate_answer("Linear Regression has predicted value 3.2 litres and MAE 3.2 with RMSE 0.6.", evidence)


def test_district_validation_rejects_population_level_overstatement():
    evidence = {"topic": "district", "rows": {"district": [["Gasabo", 100, 80.0]]}}
    assert not validate_answer("The sample percentage shows widespread population-level alcohol problems in Gasabo.", evidence)
    assert validate_answer("The sample percentage is the share of surveyed respondents reporting past-month drinking, not a population prevalence estimate.", evidence)


def test_gender_validation_rejects_male_weighted_value_as_overall_percentage():
    evidence = {"topic": "demographic", "rows": {"gender": [
        ["F", 18.00, 10000, 2760], ["M", 50.22, 10164, 2805]
    ]}}
    incorrect = "The male weighted percentage is 50.22%, which is the overall percentage for Rwanda."
    assert not validate_answer(incorrect, evidence)


def test_gender_comparison_fallback_is_grounded_and_answers_difference(monkeypatch):
    evidence = {"topic": "demographic", "source_views": ["VW_RW_WEIGHTED_STATS"], "rows": {"gender": [
        ["F", 18.00, 10000, 2760], ["M", 50.22, 10164, 2805]
    ]}}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    monkeypatch.setattr("ai_assistant.generate", lambda prompt: (
        "The male weighted percentage is 50.22%, which is the overall percentage for Rwanda.", None, {"test": True}
    ))
    result = answer_question("Explain the difference between male and female alcohol consumption in the survey.")
    assert result["generated_by"] == "deterministic"
    assert "Male weighted past-month drinking was 50.22%" in result["answer"]
    assert "18.00%" in result["answer"]
    assert "32.22 percentage points" in result["answer"]
    assert "overall unweighted comparable-sample percentage was 27.60%" in result["answer"]


def test_methodology_and_alert_purpose_are_classified_semantically():
    assert question_kind("Explain why district sample percentages are not population prevalence estimates.") == "district_methodology"
    assert question_kind("What is the purpose of monitoring alerts in this system?") == "alert_purpose"
    assert question_kind("How many alerts are currently open?") == "alert_count"
    assert question_kind("What was the historical trend from 2000 to 2024?") == "historical_trend"


def test_methodology_fallback_answers_limitation_instead_of_ranking(monkeypatch):
    evidence = {"topic": "district", "source_views": ["VW_RW_DISTRICT_STATS"], "rows": {"district": [
        ["Gasabo", 100, 80.0], ["Gisagara", 100, 70.0]
    ]}, "intent_kind": "district_methodology"}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    monkeypatch.setattr("ai_assistant.generate", lambda prompt: (_ for _ in ()).throw(AssertionError("methodology should use verified fallback")))
    result = answer_question("Explain why district sample percentages should not be interpreted as population prevalence estimates.")
    assert result["generated_by"] == "deterministic"
    assert "unweighted share" in result["answer"]
    assert "population prevalence" in result["answer"]
    assert "five highest" not in result["answer"]


def test_alert_purpose_fallback_explains_monitoring_role(monkeypatch):
    evidence = {"topic": "alert", "source_views": ["VW_RW_AI_ALERT_SUMMARY"], "rows": {"alert": [["DISTRICT", "OPEN", 11]]}, "intent_kind": "alert_purpose"}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("What is the purpose of monitoring alerts in this system?")
    assert result["generated_by"] == "deterministic"
    assert "operational conditions" in result["answer"]
    assert "not clinical diagnoses" in result["answer"]


def test_unsupported_claims_and_causal_requests_are_rejected():
    evidence = {"topic": "district", "rows": {"district": [["Gasabo", 100, 80.0]]}}
    assert not validate_answer("The difference is statistically significant and caused by alcohol availability.", evidence)
    assert not validate_answer("Survey weighting corrects the sample to represent the entire population.", evidence)
    assert route_question("What causes alcohol consumption in Gisagara?") is None
    assert route_question("Can you show me individual respondent records?") is None
    assert route_question("How many respondents are included in the survey?") == "demographic"


def test_model_response_with_unsupported_significance_claim_uses_fallback(monkeypatch):
    evidence = {"topic": "alert", "source_views": ["VW_RW_AI_ALERT_SUMMARY"], "rows": {"alert": [["DISTRICT", "OPEN", 11]]}}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    monkeypatch.setattr("ai_assistant.generate", lambda prompt: (
        "The alert count is statistically significant and proves a serious public health cause.", None, {"test": True}
    ))
    result = answer_question("What should public health authorities consider when responding to current alerts?")
    assert result["generated_by"] == "deterministic"
    assert "current open alert counts" in result["answer"]


def test_history_fallback_limits_decimal_precision(monkeypatch):
    evidence = {"topic": "history", "source_views": ["VW_RW_HISTORY_STATS"], "rows": {"history": [[2000, 8.123456], [2024, 9.987654]]}, "intent_kind": "historical_trend"}
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("Explain the historical alcohol consumption trend in Rwanda.")
    assert result["generated_by"] == "deterministic"
    assert "8.12" in result["answer"] and "9.99" in result["answer"]
    assert "8.123456" not in result["answer"]


def _district_evidence():
    return {"topic": "district", "source_views": ["VW_RW_DISTRICT_STATS"], "rows": {"district": [
        ["Gasabo", 100, 22.03], ["Rwamagana", 100, 35.00], ["Gisagara", 100, 48.59], ["Kigali", 100, 19.00]
    ]}}


def test_district_comparison_retrieves_both_requested_districts(monkeypatch):
    evidence = _district_evidence()
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("How does Gasabo compare to Rwamagana?")
    assert result["generated_by"] == "deterministic"
    assert "Gasabo (22.03%)" in result["answer"]
    assert "Rwamagana (35%)" in result["answer"]
    assert "12.97 percentage points" in result["answer"]
    assert "not population prevalence estimates" in result["answer"]


def test_district_comparison_is_case_insensitive_and_preserves_reversed_order(monkeypatch):
    evidence = _district_evidence()
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("RWAMAGANA vs gasabo: which is higher?")
    assert result["answer"].index("Rwamagana") < result["answer"].index("Gasabo")
    assert "Rwamagana (35%)" in result["answer"]
    assert "Gasabo (22.03%)" in result["answer"]


def test_district_comparison_supports_more_than_two_districts(monkeypatch):
    evidence = _district_evidence()
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("Compare Gasabo, Gisagara and Rwamagana.")
    for name in ("Gasabo", "Gisagara", "Rwamagana"):
        assert name in result["answer"]
    assert "26.56 percentage points" in result["answer"]


def test_district_typo_suggests_view_derived_name_and_does_not_substitute_silently(monkeypatch):
    evidence = _district_evidence()
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("Compare Gasabo versus Rwmagana.")
    assert result["generated_by"] == "deterministic"
    assert "Rwmagana" in result["answer"]
    assert "Rwamagana" in result["answer"]
    assert "Please clarify" in result["answer"]
    assert "22.03%" not in result["answer"]


def test_unknown_district_requests_clarification_without_omitting_known_name(monkeypatch):
    evidence = _district_evidence()
    monkeypatch.setattr("ai_assistant.retrieve", lambda topic, question: evidence)
    result = answer_question("Gasabo versus Atlantis, which is higher?")
    assert "Gasabo" in result["answer"]
    assert "Atlantis" in result["answer"]
    assert "could not identify" in result["answer"]
    assert "Available districts" in result["answer"]
