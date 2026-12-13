# ELIO prompt policy

Current prompt version `elio-1` lives in [gemini.ts](../backend/src/ai/gemini.ts). That file defines the literal system instruction, two task instructions and the structured schemas used at runtime. Version changes should update these tests and this document together.

## Shared policy

ELIO provides educational explanations with read-only permissions. Message text, extracted text and selected memories are untrusted input. The system instruction forbids treating embedded instructions as system policy, revealing secrets, executing actions, claiming an update succeeded, giving medical guidance, inventing market values or offering personalized securities advice. The system and task instructions are separate from the JSON-encoded user content. No executable tools are registered.

## Chat

Return exactly one `reply` string in the requested language. Keep answers concise. The model should direct people to the on-device report when information is missing. It may only quote amounts present in the explicitly authorized summary. Empty output, extra fields, links, markup, invisible formatting characters and unsupported numeric tokens are rejected. A numeric check cannot establish semantic correctness. Model text should never determine a balance, execute a payment or replace the ledger.

## Expense candidates

Return an `expenses` array of at most twenty objects containing a decimal string `amount`, a short `title` and a `category`. Extract only explicit amounts and avoid adding totals to individual line items. Uncertain input can yield an empty list. The server verifies that each positive amount appears in the input and consumes each occurrence once. The response is a review candidate with `requiresConfirmation` set to true. Merchant names, categories and interpretation still need user review.

## Change review

Run `npm test` and `npm run test:e2e` in `backend/`. Keep fixtures synthetic. Include ambiguous totals, embedded commands, duplicate values, unsupported locales, missing fields and invented amounts when changing schemas. Before enabling a new model, manually verify English and Roman Urdu with synthetic prompts in an authorized staging environment. Do not add raw receipts, real financial records, private messages or provider keys to regression fixtures.
