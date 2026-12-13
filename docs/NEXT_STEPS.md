# Remaining acceptance work

Start from the [feature matrix](FEATURE_MATRIX.md) and the [signed iPhone evidence](DEVICE_VALIDATION.md). The last run exercised local services only. Keep synthetic test records separate from personal data.

## Device checks requiring owner participation

1. In a test account, enable the app lock, background the app, try Face ID, cancel, and verify both device passcode and password recovery. Confirm the privacy curtain and widget display through lock and unlock.
2. Exercise [HealthKit](HEALTHKIT_SETUP.md) with selective consent. Compare steps and sleep with actual source records. Test one authorized water write, denial and retry. Try a real receipt, speech entry, haptics, audio interruption, silent switch and reduced motion.
3. Place the widget and test its controls. Check a focus timer on the Lock Screen and Dynamic Island. Verify reminders and Siri, including a stale entry from another workspace. Use a paired watch for the [optional companion](TESTING.md).
4. Use two signed devices for interrupted sync, revocation, simultaneous deposits and cancellation during token renewal. Verify repair after an offline conflict. Profile long-term storage, memory, launch, background wakes and energy.
5. Review the remaining English-only screens and longer text with fluent readers. Run VoiceOver across reports, charts, calendars and critical forms. Broaden the statement corpus with authorized de-identified exports and different issuer layouts. Test mixed photo/text PDFs and source line omissions. Validate the actual schedule against a lender’s statement before relying on estimates.

## External services and release controls

- Rotate the chat-shared development [Gemini key](GEMINI_SETUP.md). Use separate environment credentials, spending ceilings and provider controls. Confirm free quota or obtain billing approval before live inference. Evaluate actual response quality with non-sensitive fixtures.
- Use a verified domain and test mailbox for [Resend](EMAIL_SETUP.md). The private lab uses only development email. Configure a controlled HTTPS site, apple-app-site-association and signed Associated Domains to activate the tested universal-link parser.
- Licensing and distribution rights need confirmation before using live securities feeds or commercial weather. Daily reference alerts depend on device refresh and source freshness. No automatic trading is supported.
- Complete the [Railway checklist](RAILWAY_DEPLOYMENT.md) before pushing to the linked branch. Review staging infrastructure and backup retention, run live health and restore rehearsals, and change reserved API origins only after validation.
- Review privacy labels, security controls, data retention, consent text and product terms independently. Complete App Store Connect configuration, sandbox restore, family and billing checks before [TestFlight](TESTFLIGHT_SETUP.md). No build is approved for public distribution.
