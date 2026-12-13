# Apple Health and private wellness data

LIVORA reads only the metrics you turn on in **Wellness → Apple Health**. Each switch opens the system authorization flow for a single metric when needed. **Export new drinks** separately requests permission to write dietary water. The demo workspace never requests HealthKit access or exports sample drinks.

## Configure a signed iPhone build

1. Open the LIVORA project under `apps/ios`. Choose the main iOS target and a signing team with a registered App ID. Enable HealthKit and HealthKit Background Delivery on that App ID and refresh its development provisioning profile.
2. Check **Signing & Capabilities** against `LIVORA/LIVORA.entitlements`. The app requests `com.apple.developer.healthkit` and `com.apple.developer.healthkit.background-delivery`. It uses complete file protection for application data. Widget and Watch targets do not query HealthKit.
3. The project definition in `apps/ios/project.yml` generates both `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription`. Keep the usage descriptions in sync with any new data types before regenerating the Xcode project.
4. Run the iOS app on a compatible, unlocked iPhone. Sign in outside the demo, open **Wellness → Apple Health**, and enable a metric you want to see. Use the Health app to review or revoke the permissions granted to LIVORA.

Apple describes the relevant setup in [Authorizing access to health data](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) and [Executing observer queries](https://developer.apple.com/documentation/healthkit/executing-observer-queries).

## Reading the dashboard

| Metric | Daily summary |
| --- | --- |
| Steps, walking and running distance, active energy, dietary water | HealthKit cumulative statistics across available sources in steps, km, kcal and mL |
| Heart rate and resting heart rate | Daily arithmetic averages in bpm |
| Body mass | Most recent recorded weight for the day in kg |
| Sleep | Union of recorded asleep intervals in hours. Noon-to-noon windows keep stages of a typical night together. Awake and in-bed-only time is excluded. |
| Mindful time | Combined duration of recorded sessions in minutes, after merging overlaps |
| Workouts | Workout minutes split at local midnight, with overlapping recordings reconciled and a list of recent sessions |

The charts show the last 7 or 30 days. The averages include only days with a reading. A dash means no visible value. Apple intentionally limits what an app can infer about read authorization. A denied read, limited history and missing samples can all leave gaps. A successful authorization request alone cannot establish that reading was granted.

The app relies on HealthKit statistics to aggregate quantities instead of adding each device’s sample list. Workout overlap detection is an estimate when devices disagree about pauses. For each overlap LIVORA uses the largest ratio of active time to elapsed time among the recordings that cover it. Sleep summaries require a compatible source or manual input. A daytime sleep episode after noon falls in the next night’s window. These displays are personal tracking tools and provide no diagnoses.

**Wellness → Log** records a local daily measurement. The latest manual entry for a metric on that day takes precedence over Apple Health in LIVORA. Deleting it reveals any earlier reading. These entries never write to HealthKit.

**Water** counts drinks logged in LIVORA. **Activity & trends → Dietary water** shows the separate Apple Health total, which may already include exported drinks. Export affects only new drinks. Each write uses the local record ID as the HealthKit synchronization identifier. If writing fails, the entry remains local. After checking write permission, choose **Retry Apple Health export** beside that drink in Water history. A retry reuses the same synchronization identifier. Old drinks that predate permission have no retry action. Turning export off or deleting a local drink leaves previously exported samples in Health. Manage these copies in the Health app.

## Storage and lifecycle

- Raw HealthKit samples remain in memory. Data from observer callbacks refreshes the current summaries. LIVORA requests at most hourly background delivery. The system controls delivery timing. Foreground reconciliation covers missed updates.
- On cold launch the app registers observers for saved metric choices when the signed-in account and its protected data are readable. Logout removes observers and clears the in-memory readings. Turning a metric off stops its observer and removes the cached values. System authorization is managed independently in Health.
- The account’s protected local SwiftData store has a separate private snapshot for manual wellness records, moods, water, reminders, journals, habits, habit logs and life preferences. A single transaction updates both private and general snapshots. The migration splits older combined payloads on load. Private kinds are excluded from the network queue. The store uses no CloudKit container and its directory is excluded from backups.
- Journal images are re-encoded at a maximum dimension of 1,600 pixels and stored in the account’s protected `Journal` directory, excluded from backup. Signing out preserves local records. Account erasure removes the account’s local directory. Device loss or app removal can permanently remove local records.
- The optional wellness widget setting shares daily water, step and habit progress with the widget and paired watch. The step total may come from a manual reading or Apple Health. A paired watch can also receive up to ten unfinished habit names. The widget receives only the count and progress. Raw HealthKit samples, journal entries and habit names stay out of the shared widget snapshot. A user-requested local JSON export includes intimate record text and image references. Store exports somewhere private.
- Task and focus records use the application’s regular account sync. Avoid entering intimate health details into task names or focus categories. Private reminders display a generic notification. Open Wellness to read your instructions. Notifications depend on system settings and may be delayed.
- Calendar export uses [Apple’s event editor](https://developer.apple.com/documentation/eventkit/accessing-calendar-using-eventkit-and-eventkitui). The user reviews a new event and picks its calendar. Changes to a task do not update an exported event.

## Local comparisons

Turn on **Lifestyle & spending** from Wellness or Insights. Daily lunch and work selections save as private wellness records. The profile switch may synchronize with the rest of your account. Clearing a selection removes its signal. Turning off comparisons disables the analysis without deleting check-ins.

The report uses completed dates in the profile time zone and gross expenses in the selected currency. It excludes transfers, repayments, refunds and dates without purchases. A completed Work focus session can supply the last recorded finish time if no manual work check-in exists. The late-work cutoff is 8 PM. No journal text, medication information, body metrics or HealthKit readings enter the analysis.

Daily comparisons need five purchase days in each group and at least three nonzero observations overall. The weekly restaurant comparison uses weeks wholly inside the selected period with at least three matched purchase and lunch days. It compares weeks with two or more home lunches and weeks with none. Each group needs at least three weeks. The figure is an average of the weekly means per matched day. The report describes associations only. These counts depend on how consistently purchases and check-ins are recorded.

## Reminders, widgets and focus

**Wellness → Sleep schedule & reminders → Delivery preferences** controls notifications by category. Recurring reminders support selected weekdays. Task reminders can fire up to one day early. If the advance time has passed when saving, the task deadline becomes the fallback. Quiet hours silence notification sounds for every category, including medication, without changing the delivery time. The operating system still controls final delivery. The demo does not schedule notifications.

The iPhone and widget targets share a filtered, device-only Keychain snapshot using the common access group ending in `app.livora.glance`. The first access group on each target remains private. Use the same team prefix for both products. Daily snapshots expire at the next local midnight. Widgets use authenticated foreground actions. A stale workspace identifier, changed glass size, stale focus session or locked account sends the user to the corresponding screen for review instead of changing the record.

A running focus session has an absolute deadline. Pause stores fractional seconds remaining and ends the Live Activity. Resume computes a new deadline. Ending the session, disabling the Live Activity, or logging out clears matching activities. iOS can keep the stale Lock Screen presentation until LIVORA next executes. The watch uses the paired phone for actions. Keep LIVORA open and unlocked on iPhone when using those controls.

The DEBUG previews **Sleep gaps** and **Workouts** in `LIVORA/Life/Wellness.swift` use 31 days of chart-only sample data. These fixtures create neither database records nor HealthKit samples.

## Verification

Run the LIVORA scheme’s unit tests, including `LifeTests`. The tests cover absent readings, explicit zeros, override behavior, interval overlap, daylight saving time, habit streaks, monthly recurrence, focus restoration, private data segregation, migration, account isolation, cross-domain sample thresholds, focus expiry, widget authorization, quiet hours, deadline offsets and a 10,000-task history.

Use a physical device for the following checks. Apple does not support HealthKit background server queries in Simulator.

1. Deny read permission for one metric with no manual entries. Confirm that the chart shows missing data. Grant another metric and verify its actual values in Health.
2. Disable an enabled metric and check that readings disappear. Re-enable it, add an authorized measurement in Health, return to the app and review the refreshed chart. Repeat after a cold launch and after locking and unlocking the device.
3. Keep export disabled and log a glass of water. Confirm that Health is unchanged. Then opt in, log one new drink and confirm that Health contains exactly one new sample. Check the behavior after revoking write permission.
4. Create a reminder and a journal entry with a photo. Relaunch offline. Confirm that both remain readable to their owner and unavailable to a second account. Inspect the sync queue for excluded private kinds without logging the content.
5. Start a short focus session, pause and resume it. Check the Lock Screen and Dynamic Island on supported devices. Background the app past the deadline and reopen it. Confirm a single completion in history and no running activity. The system can show a stale activity until the app reconciles. The countdown uses an absolute end date.
6. On a signed phone, add Water and Focus widgets. Test the configured glass size, start and pause controls, a locked account, and switching accounts before acting on a stale widget. Confirm that the stale action makes no change.
7. On a paired watch, test focus start, pause, resume and confirmed cancellation. Check that habit titles disappear when the optional wellness widget setting is off.
8. Check a selected-weekday reminder and an early task alert across a time-zone change. Verify the next scheduled times in Delivery preferences and validate sound behavior inside and outside quiet hours.
