# Requirements and evidence

Section numbers refer to [the retained brief](PRODUCT_REQUIREMENTS.md). Paths in the iOS column start in apps/ios/LIVORA unless noted. Tested applies to named paths only. In progress means the section has implemented behavior but does not meet every acceptance condition in §53. Pending items and external checks remain in scope.

| § | State | Implementation and evidence | Open work |
| --- | --- | --- | --- |
| 01 | Implemented | 109 core strings translated into Urdu and Arabic, compact RTL captures, regional units and ELIO language | Long-form text and remaining secondary labels still use English |
| 02 | Tested | Environment recorded, repository inspected, original brief and checkpoints retained | Maintain after changes |
| 03 | Implemented | Swift 6, iOS 26, native glass, NestJS, Prisma, personal-team iPhone build, App Intents and refresh | Provider testing and full signed device matrix |
| 04 | Tested | Monorepo, app, widget, watch, tests, backend, infrastructure and shared schemes build locally | Hosted CI |
| 05 | Blocked by external dependency | Public Crestly page and supplied direction used. Reel inaccessible | Exact reel interaction and audio review if the video becomes available |
| 06 | Implemented | Native typography, chart interaction, platform tabs and controls. Design reference notes | Further physical design review |
| 07 | Implemented | Shared Design constants for typography, spacing, radius, motion, symbols and surfaces. Increased contrast and RTL samples | Complete VoiceOver and contrast review across forms |
| 08 | Implemented | System tabs, glass toolbar, interactive glass buttons, grouped header effects and transitions | Verify refraction and contrast on device |
| 09 | Implemented | Climate, Atmosphere and EvergreenGrove. City-only weather and solar times in Debug, native tilt, mist, shafts and particles. Climate fixtures pass | Physical tilt and energy tuning. Commercial weather usage needs separate terms |
| 10 | Implemented | Credit check and single-image estimate. Original stills and generated icon recorded in ASSET_MANIFEST | No paid Higgsfield or Blender render needed |
| 11 | Requires real-device validation | 15 audio and haptic mappings, event switches, drag, drop, warning, focus and previews | Silent switch, interruptions, physical tuning |
| 12 | In progress | Number transitions, rings, calendar selection, matched geometry, drag, swipe, refresh and contextual loading | Full motion audit, ProMotion and energy profile |
| 13 | Tested | Four XCUITests plus LinkRoute allowlist, authenticated Siri allowance and expense drafts, notification briefing navigation | Owned HTTPS domain, AASA and production Associated Domains entitlement. Live Siri and notification delivery |
| 14 | Implemented | Native launch storyboard, skippable illustrated welcome pages, just-in-time permissions. Simulator captures | Accessibility audit of the full intro |
| 15 | Tested | OTP, password fallback and session controls. Verified change of email with fresh credentials and session revocation. Swift bridge and HTTP tests | Resend delivery, biometric and protected-data transitions with real consent |
| 16 | Implemented | Progressive setup with optional income, bills, debt and savings context. Confirmable finance drafts, separate opening balances and tests | Employment and communication preferences remain descriptive |
| 17 | Implemented | Reordering, hidden and compact cards, goal progress, monthly surplus ring, actual spending, activity, private notes, city weather and masked values | Wider device and accessibility review |
| 18 | Tested | Cycle calculations, normalized references, pay-day keys, duplicate warning and explicit local reconciliation. Swift and concurrent HTTP fixtures | Review legitimate same-day deposits with identical details |
| 19 | Tested | Account ledger, reconciliation by statement date and explicit adjustment, separate currencies and transfer tests | More issuer-specific fixtures |
| 20 | Tested | Receipt editor, CSV and XLSX, bank/card sign templates, paired debits and credits, omitted text and source row review. Parser and statement-picker tests | Real receipt and bank layout recognition accuracy |
| 21 | Tested | BudgetProposal, category and strategy selection, bulk review, rollover and ELIO suggestions. Finance fixtures | Usability testing with actual budgeting patterns |
| 22 | Tested | PurchaseAssessment, cash-flow timeline, installments and goal delay math, planning UI and finance tests | Wider interaction matrix |
| 23 | Implemented | Goals, RecordDetail, contributions, reminders, history and transfer semantics. FinanceTests plus screenshot | Device delivery and celebration QA |
| 24 | Tested | Fixed and declining interest estimates, payoff scenarios, partial repayment schedules and tests | Individual lender terms require statement review |
| 25 | Implemented | Recurring evidence, overlaps, due date comparisons, price changes and review actions | Physical reminder timing |
| 26 | Implemented | Period normalization, interactive chart modes, accessible chart summaries and period tests | Physical VoiceOver walk-through, cloud explanation quality |
| 27 | Tested | Daily immutable observations and wellness-v1 weighted component parity, missing-data and rounding fixtures on both platforms | Offline simultaneous observations can share a calendar day |
| 28 | Tested | Stored scenarios, goal impact and return projections with finance tests | Further review of assumptions |
| 29 | In progress | ECB opt-in background checks, dated World Bank country comparisons, historical manual alerts and business scenarios with fixtures | Licensed real-time securities feeds, freshness and alert delivery on device |
| 30 | In progress | Local follow-ups across periods, voice intents, wellness and task drafts, narration and native review. ConversationContext and LocalAssistantTests | More general multi-turn language coverage and real speech input |
| 31 | In progress | On-device eligibility, cloud context selection, quota plus optional USD admission ceilings tested across concurrent principals | Actual project billing, live generation, provider-side caps and output evaluation |
| 32 | Tested | Morning and evening routing, tasks, habits, savings progress, local wellness, allowance and recommended next action. XCUITest and screenshot | Device scheduling and audio delivery |
| 33 | Requires real-device validation | HealthReader, observers, goals, trends and local-only state. LifeTests cover missing readings, overlap and DST | Physical permissions, source reconciliation, background wake, Apple Health writes |
| 34 | Requires real-device validation | Water export retry, local daily entries, custom weekdays, category controls and quiet hours. Planning tests | Real HealthKit writes and notification timing |
| 35 | Implemented | Habits, weekly matrix, rest days, selected weekdays, streaks, history and goals. LifeTests | Haptic and notification QA |
| 36 | Tested | Planner filtering, private photo journal, editable reminders, calendar editor, recurring tasks and 10,000-task fixture | Physical Calendar access and interaction checks |
| 37 | Requires real-device validation | Session reconciliation after sync, guarded controls, activity deadlines, duplicate and recovery tests | Dynamic Island and Lock Screen delivery |
| 38 | Tested | Opt-in weekday, lunch and late-work observations with minimum group sizes, exposure and missing-data tests | Validate usefulness with consented longer histories |
| 39 | Requires real-device validation | Shared Keychain, interactive foreground widget intents, expiry checks, watch assets and successful optional embedded watch Release build | Paired Watch, Siri invocation and OS widget refresh |
| 40 | Tested | Atomic linked sync batches, conflict-aware retries, 10,000-operation queue readback, receipt field exclusion, exact replay and HTTP rollback tests | Physical network loss on two devices with live sessions |
| 41 | Tested | Three migrations, domain constraints, zero drift, synthetic backup restore, audit and tombstone verification | Hosted recovery and retention rehearsal |
| 42 | Tested | 106 paths, 215 operations, schema validation and generated TypeScript and Kotlin bindings both compiled. Swift end-to-end round trip | SDK clients supply their own serialization and transport |
| 43 | Blocked by external dependency | GitHub-linked Docker build, startup migrations, container test and optional Railway IaC | Hosted database, service variables, domain and live health check |
| 44 | Tested | Private local configuration, boot validation, placeholder example, model listing and exclusion check | Rotate the chat-supplied key, create separate hosted credentials |
| 45 | In progress | Auth guards, owner isolation, Keychain, optional AI, private journal, deletion, export and privacy manifest | Independent assessment, legal review, retention, proxy and App Attest decisions |
| 46 | Implemented | Verified email change, per-event feedback, briefing schedules, private toggles, quiet hours, reminder lead times, widget privacy and export | Hardware permission acceptance |
| 47 | Tested | Xcode StoreKitTest sessions cover Premium and Family, renewal, expiry, refund, retry and grace periods. Access reconciled against signed renewal state | App Store Connect products, sandbox restore and actual Family Sharing |
| 48 | Tested | Six prior demo cycles and isolated data. 31-day wellness preview fixtures include missing readings and workouts | Physical demo presentation review |
| 49 | Tested | Extended tests cover amount and timing rules, retries, authorization, hardware boundaries, StoreKit, 10,000-record samples and four UI paths | Hosted CI and device system tests |
| 50 | In progress | 31 simulator captures including light, dark, increased contrast, larger text, Urdu, Arabic, forest, statement review and briefing. Signed iPhone launch, Keychain readback, SwiftData, Vision and private HTTPS passed. See [device evidence](DEVICE_VALIDATION.md) | Full VoiceOver, battery, dropped frames, keyboard and error-state matrix |
| 51 | In progress | Implementation across all 15 phases in this checkout | Release gates in NEXT_STEPS |
| 52 | Implemented | README links to the documentation set and exact local reproduction steps | Update deployed URLs only after authorization |
| 53 | In progress | Automated evidence, security and screenshot review recorded | Open criteria remain explicitly tracked |
| 54 | In progress | Working local product, server and deployment preparation | Distribution and paid services intentionally left untouched |
