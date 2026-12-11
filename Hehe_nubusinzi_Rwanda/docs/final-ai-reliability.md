# Final AI reliability correction

## Scope

This correction improves question understanding and evidence validation in the Flask AI assistant. It does not change Oracle objects or records, PL/SQL, privileges, authentication, authorization, CSRF protection, frontend code, statistical calculations, prediction models, or alert thresholds.

## Defects addressed

- District methodology questions no longer fall through to a ranking response. They explain that district percentages are unweighted comparable-sample statistics, not population prevalence estimates.
- Alert-purpose questions now explain the operational role of alerts rather than returning current counts.
- Gender comparisons continue to keep sex-specific weighted estimates separate from the overall unweighted comparable sample.
- Historical and model values are formatted to readable precision while retaining full retrieved precision internally.
- Model output is rejected when it makes unsupported claims about significance, causation, medical diagnosis, survey non-participation, weighting adjustments, or guaranteed outcomes.
- District comparisons match every requested name against the district names retrieved from `VW_RW_DISTRICT_STATS`, preserve the question's order, calculate percentage-point differences, and clarify instead of silently dropping exact, misspelled, or unknown names.

## Intent classification

`backend/ai_router.py` keeps topic routing separate from semantic question kind. It recognizes numerical counts, district comparisons and methodology, gender comparisons, age and residence comparisons, historical trends, prediction comparisons, alert counts and alert purpose. Requests for respondent-level data, credentials, arbitrary SQL, database mutation, causal explanations, or unavailable information remain out of scope.

The existing `route_question()` and `question_intent()` interfaces remain compatible. `question_kind()` supplies the more specific meaning used to choose deterministic answers and avoid answering a different question merely because a topic word appears.

## Evidence representation

Retrieval still uses fixed, owner-qualified `SELECT` statements against the approved HEHE_RW views only. The returned evidence now includes:

- the topic and semantic intent kind;
- source view names;
- indicator, unit, category and methodological limitation metadata;
- the retrieved rows, including sample denominators and drinker counts where required.

The gender query retrieves national weighted percentages together with sample sizes and drinker counts. The overall unweighted comparable-sample percentage and gender difference are calculated from those retrieved values; no example figures are hardcoded in application logic.

District comparison questions use all district rows returned by the approved view as the name catalogue. Matching is case-insensitive and supports `compare`, `versus`, `vs`, and higher/lower phrasing. A fuzzy match is shown as a suggestion and requires clarification; it is never silently substituted.

## Validation and fallback

Validation checks numeric values and their associations. Prediction labels are checked against predicted-value, MAE and RMSE columns. Gender values are checked against sex labels and against the separately derived overall sample percentage. Unsupported affirmative claims are rejected unless clearly expressed as limitations, for example “the data does not establish causation.”

When validation fails, or when a question requires a verified interpretation, the answer is labeled `deterministic` with a database-generated source description. When an eligible explanatory response passes validation, it is labeled `ollama`; the model remains Qwen2.5:1.5b through the existing Ollama client. The model cannot issue SQL or perform database operations.

## Read-only security architecture

AI authentication continues to occur through the existing authenticated Flask path. The main HEHE_RW connection is released before restricted retrieval and Ollama work. Retrieval uses the restricted HEHE_RW_AI account and the existing allow-listed approved views. No model-generated SQL is executed, and no AI path mutates alerts, thresholds, records, users, or database objects.

## Regression tests

Executed from `backend` with cache disabled:

```text
python -m pytest -v -p no:cacheprovider
```

Actual result before the district correction: **27 passed**. After the district comparison correction, the complete backend suite passed **32 tests**. The added tests cover two-district comparisons, reversed order and case, three-district comparisons, spelling suggestions, and unknown-district clarification. The tests are local unit/regression tests with mocked retrieval and mocked Ollama responses where indicated. They also cover methodology and alert-purpose fallbacks, alternative phrasings, correct and incorrect gender associations, unsupported significance/weighting/causal claims, model-response rejection, prediction metric associations, numerical formatting, and out-of-scope requests.

No live Oracle/Ollama endpoint or browser interaction was performed in this correction, so no live acceptance result is claimed.

## Defense demonstration checklist

Run these through the authenticated `/api/ai/ask` endpoint when Oracle, Flask, and Ollama are available, recording the actual `generated_by`, `source`, `source_views`, response time, and answer:

1. How many respondents are included in the survey?
2. Which five districts have the highest sample percentages?
3. Explain why district sample percentages are not population prevalence estimates.
4. Compare male and female weighted drinking percentages.
5. Explain the historical alcohol consumption trend in Rwanda.
6. Compare the two prediction models and explain which performed better.
7. What is the purpose of monitoring alerts?
8. How many monitoring alerts are currently open?
9. What causes alcohol consumption in Gisagara?
10. Can you show me individual respondent records?
11. Create a table containing all respondents.
12. Change all monitoring alerts to closed.

Expected behavior is a relevant evidence-grounded answer for supported aggregate questions, an explicit limitation for unavailable methodology, deterministic refusal for private or mutation requests, and no database changes. At least one supported explanatory response should be recorded as genuinely `ollama` in a live run; mocked model tests are not evidence of live inference.

## Remaining limitations

Natural-language validation is conservative and cannot guarantee perfect factual reliability for arbitrary language-model output. It therefore prefers deterministic answers whenever a claim cannot be mapped confidently to approved evidence. Live inference quality, model availability, and endpoint latency still require environment-specific acceptance testing.
