# iPhone check • 14 December 2026

The personal development team signed the iPhone app and widget, with HealthKit and file protection. The first automatic profiles included an empty App Groups list. The phone and extension now share an expiring, filtered snapshot through a dedicated Keychain access group. The user's Keychain session stays in the main app’s private group.

The test used a wired, paired **iPhone 15 Pro Max running iOS 27.2.1**. Apple’s device tool installed LIVORA and reported a successful foreground launch. A second process query confirmed that LIVORA was running. The demo used fictional data. The Local Network permission required owner interaction. After approval, the rerun passed the HTTPS probe.

| Check | Observed result |
| --- | --- |
| Demo | Live ledger contained transactions. |
| File protection and persistence | A disposable SwiftData store round-tripped a synthetic PKR 1,200 expense and a private journal fixture. Only the expense entered the queue. The temporary store was removed. |
| Widget summary | The app read its current workspace generation from the shared Keychain. Actual Home Screen widget rendering remains a separate test. |
| Vision | On-device recognition read a programmatically printed receipt and extracted its expected PKR 1,250 total. The test used no camera image. |
| Connectivity | A debug process received its temporary lab configuration, pinned the Mac certificate and successfully read the development API readiness response over HTTPS. |
| Supported hardware | HealthKit availability, document camera capability and device-owner authentication capability each returned true. |

The application wrote only Boolean results into its diagnostic file. No private user records, credentials, photos, biometric samples or health data were collected. The Mac separately ran a synthetic client through the same bridge with email registration, local OTP, verified email change, atomic replay, six deliveries of one expense and deletion. That test ran on the Mac.

## Railway production check

On 14 December 2026, the signed Debug build used the Release API origin as a build override. The iPhone 15 Pro Max launched the demo and verified the hosted readiness response directly with the private bridge disabled. The Mac recorded eight consecutive HTTP 200 responses over 77 seconds. This check did not submit personal data or test a live email account.

## Running another session

Regular Debug launches on a physical iPhone now use Railway without a build override. To connect to the local test server instead, follow the [debug launcher guide](DEVELOPMENT_BRIDGE.md). The bridge expires after one hour. The launch environment is temporary and belongs to the launched process. A future cold launch can use the existing local workspace offline. A fresh development connection requires a new launch from the Mac. Keep using fictional accounts with the local service. Local test mail stays in the [private Mac outbox](EMAIL_SETUP.md).

Check biometric/passcode fallback, camera glare, microphone and narration, selective health access, notification arrival, Lock Screen privacy, widget and watch controls, Siri, Live Activities, silent mode, frame pacing and energy with the owner. No actual sensor sample, StoreKit charge, cloud generation or public upload was needed for this run.
