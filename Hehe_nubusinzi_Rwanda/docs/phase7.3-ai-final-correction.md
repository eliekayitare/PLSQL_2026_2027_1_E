# Phase 7.3 — AI Assistant Final Correction

## Status

Phase 7.3 is partially completed. Intent routing, evidence selection, deterministic fallback explanations and model-state presentation were corrected. The mandatory five-question authenticated Qwen test was not executed in this environment because application passwords require interactive collection; therefore five genuine Qwen responses cannot be claimed.

## Root-cause findings

The previous `is_exact_fact_question` function treated broad words such as `alert`, `district`, `prediction`, `historical` and `sample` as proof that a question was numerical. This caused interpretation questions to bypass Qwen. The model was therefore invoked for only some phrasings and was not invoked for the district and alert interpretation questions.

The Ollama client used a short model request path but did not expose a distinct generating state in the frontend. Its readiness state was based on preload/model-process state and could remain stale after a timeout until the cooldown elapsed. The client already used a single-flight lock, keep-alive and separate cold/warm timeout configuration; recovery after the cooldown was added.

The previous demographic retrieval path loaded age, gender, residence and weighted rows for every demographic question. Retrieval is now selected by the question: gender interpretation uses weighted gender evidence, age questions use age evidence, residence questions use residence evidence, and only broad demographic questions load all three relevant groups.

## Implementation changes

Modified:

- `backend/ai_router.py` — added independent analytical/numerical intent detection.
- `backend/ai_retrieval.py` — added question-specific demographic evidence selection and accurate source-view reporting.
- `backend/ai_assistant.py` — routes analytical questions to Qwen, improves deterministic fallback explanations, and returns topic/intent metadata.
- `backend/ai_validation.py` — accepts legitimate rounded and derived evidence values while retaining conservative numerical checking.
- `backend/ollama_client.py` — retries preload after cooldown and preserves single-flight inference protection.
- `backend/config.py` — default maximum generated tokens reduced to 40 to match the approved concise benchmark configuration.
- `backend/.env` and `backend/.env.example` — documented `OLLAMA_MAX_TOKENS=40`.
- `frontend/src/AIAssistant.jsx` — displays `Qwen generating` during active requests and refreshes readiness afterward.
- `backend/test_ai_routing.py` — added routing and mocked model-invocation regression tests.

No Oracle objects, records, privileges, map assets, authentication controls or unrelated pages were modified.

## Routing verification

The following five analytical phrasings now route to Qwen intent:

1. Gender differences — demographic / analytical.
2. Historical monitoring need — history / analytical.
3. Linear Regression selection — prediction / analytical.
4. District-officer interpretation — district / analytical.
5. Alert response considerations — alert / analytical.

Exact questions such as open-alert counts, Gasabo's percentage and the selected prediction model remain numerical and bypass Qwen for immediate deterministic answers.

## Tests actually executed

- Backend regression and new routing tests: **15 passed**, one existing pytest cache-permission warning.
- React production build: the first post-change attempt exceeded the execution limit; the retry encountered a generated-output `EBUSY` lock on `frontend/dist/favicon.svg`; a further retry was stopped after becoming unresponsive. A successful post-change production build is therefore unverified in this turn.
- Browser testing: not performed by this agent.
- Live authenticated Qwen tests: not performed because passwords could not be collected interactively.
- Database baseline and HEHE_RW_AI privilege recheck: not rerun in this turn; previously verified values remain documented in earlier Phase 7 reports.

## Performance evidence

No new genuine application inference measurement is claimed. The approved prior direct Qwen measurements remain:

- Cold request: 104.34 seconds total, approximately 95.58 seconds model loading.
- Warm request: 1.42 seconds total, approximately 0.82 seconds generation.

These were short direct prompts and are not proof of application-prompt performance. The five required authenticated endpoint measurements remain pending.

## Remaining limitations and completion decision

The current evidence demonstrates corrected routing and safe fallback behavior, but does not demonstrate five genuine Oracle-grounded Qwen responses through the running Flask API. Phase 7.3 is therefore **partially completed**, not fully verified.

Run the following from an interactive project terminal to complete the live requirement without exposing passwords:

```powershell
python tests\phase7_comprehensive_live.py
```

The live report must count only responses whose `generated_by` value is `ollama`; deterministic responses do not satisfy the genuine-AI acceptance target.
