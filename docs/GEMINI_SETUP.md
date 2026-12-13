# Gemini setup

The backend uses the [Gemini generateContent REST API](https://ai.google.dev/api/generate-content) and [structured JSON responses](https://ai.google.dev/gemini-api/docs/structured-output). No Google SDK or API key belongs in an iOS bundle.

1. Review the project's data-use policy, billing limits and available models in Google AI Studio. Choose a currently accessible text model supporting structured output from the [official model catalog](https://ai.google.dev/gemini-api/docs/models).
2. Place the API key in the sealed backend variable `GEMINI_API_KEY`. Put the bare model identifier, without a `models/` prefix, in `GEMINI_TEXT_MODEL`. Use separate values and quotas per environment.
3. Set `AI_DAILY_REQUESTS` and `AI_DAILY_TOKENS`. Defaults are ten attempts and 30,000 tokens per owner per UTC day. A zero limit disables provider calls. Set independent billing and project quota controls at the provider.
4. Restart the service. Sign in with a synthetic test account, opt into cloud processing and submit a non-sensitive question. Inspect `GET /api/v1/ai/usage` for request count and token consumption. A provider request can incur a charge. Run this live check only with authorization.
5. Disable cloud processing in the app and verify that the local tools still work. Remove either backend variable to disable cloud generation for everyone.

`GEMINI_VISION_MODEL` is reserved for future consented image workflows. The current release performs OCR on the device and accepts bounded text only. No model is selected implicitly. A missing key or model yields 503 while budget calculations, analytics, memory management, and the optional public exchange-rate provider remain independent.

Local tests substitute a provider and never use a supplied Gemini key. A successful mock test does not establish external availability, model support, billing status or response quality. See [AI architecture](AI_ARCHITECTURE.md) and [prompt policy](AI_PROMPTS.md).

## Optional USD admission limits

Set `GEMINI_MAX_USD_PER_MILLION_TOKENS` to an operator-verified conservative upper bound covering the most expensive relevant token class. Then set one or both of `AI_USER_DAILY_USD` and `AI_PROJECT_DAILY_USD` for per-account and whole-service UTC day ceilings. Values are unsigned decimal strings with up to six fractional digits. Blank limits are disabled. Zero blocks admission. Configuring a limit without a positive rate stops startup. The rate must be reviewed when models, prices or service tiers change.

The server reserves 8,192 tokens at the configured rate, rounding expected cost upward to whole microdollars. Concurrent attempts share a transactionally updated project-day budget. Successful results replace the reservation with an estimate based on reported token count. Failures retain their reservation. The project total excludes account identifiers and survives individual account deletion. Changes apply prospectively and do not reprice earlier usage. Protect the provider account separately against out-of-band usage, non-token charges and pricing changes. No currency estimate is an invoice.
