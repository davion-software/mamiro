<p align="center">
  <img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="88" alt="Mimo, the Mamiro app icon">
</p>

<h1 align="center">Mamiro</h1>

<p align="center">
  A medication cabinet and reminder app for iOS and Android by Davion Software.<br>
  Your schedules, dose history and pill counts stay on your device.
</p>

<p align="center">
  <a href="#try-mamiro">Try Mamiro</a> · <a href="#reminders">Reminders</a> · <a href="#development">Development</a> · <a href="#notification-qa">Notification QA</a>
</p>

## A day with Mamiro

<p align="center">
  <a href="docs/screenshots/today.png"><img src="docs/screenshots/today.png" width="31%" alt="Today with three medicines due at 8 AM, two later doses and a refill reminder"></a>
  <a href="docs/screenshots/alarm.png"><img src="docs/screenshots/alarm.png" width="31%" alt="Alarm with three pending doses and individual or group actions"></a>
  <a href="docs/screenshots/history.png"><img src="docs/screenshots/history.png" width="31%" alt="Seven-day history with a selected day's taken and skipped doses"></a>
</p>

**Today** groups medicines by time. If three are due at 8 AM, one alarm lets you select a medicine to take, snooze or skip. You can also review and confirm the remaining doses together. If you make a mistake, use **Undo** to reopen the dose and restore any pill deducted from inventory.

**History** shows the last seven days, a streak and a log of recent actions. Tap a date to see its timeline. The weekly percentage counts taken doses out of all taken, skipped and missed doses. Pending doses stay out of the calculation.

When you edit a time or weekday, Mamiro keeps the schedule that applied to earlier doses. Removing a reminder during its two-hour window cancels the pending dose. Completed, skipped and already missed doses keep their outcomes. For installations upgraded from schema v3 or earlier, Mamiro can recover explicit log entries, but it cannot reconstruct schedules that older releases overwrote.

## Try Mamiro

<p align="center">
  <a href="docs/screenshots/welcome.png"><img src="docs/screenshots/welcome.png" width="23%" alt="Welcome screen with options to add a first medicine or explore Mamiro"></a>
  <a href="docs/screenshots/medications.png"><img src="docs/screenshots/medications.png" width="23%" alt="Searchable cabinet with low stock and expanded medication details"></a>
  <a href="docs/screenshots/editor.png"><img src="docs/screenshots/editor.png" width="23%" alt="Medication editor showing appearance, schedule and remaining pills"></a>
  <a href="docs/screenshots/settings.png"><img src="docs/screenshots/settings.png" width="23%" alt="Settings for notifications, sound, vibration, snooze and theme"></a>
</p>

1. Start with an empty cabinet. Choose **Add my first medicine** or **Explore Mamiro**. No account or server is required.
2. In **Meds**, add a name and dosage, choose a pill shape and color, then set times and days. Optionally track stock and set a refill threshold.
3. Allow notifications and use **Settings → Test** to try an alarm. The app follows the device language (English or Spanish) and 12/24-hour preference.

These screenshots show the Flutter interface with sample data. Select any image to view it at full size.

> [!WARNING]
> **Settings → Advanced → Restore demo cabinet** replaces your medicines and deletes your dose history. Use it on a test device. **Clear all data** removes the cabinet and history and resets preferences. Both actions require confirmation and cannot be undone.

## Local data and privacy

Mamiro stores the cabinet in a private SQLite database. The app asks iOS to exclude its Application Support directory from backup. Data protection allows notification actions after the first unlock following a restart. On Android, the app disables backup and excludes its data from cloud backup and device transfer. Do not rely on a phone backup to restore the cabinet after reinstalling or changing devices.

Medication notes stay inside Mamiro. Reminder text can still show medication names and dosages. Check the phone’s notification preview and lock-screen settings if other people can see the device. Clearing the cabinet also removes schedule changes and any leftover copy from the old preferences store. These settings do not delete backups made by earlier releases.

## Reminders

The phone repeats daily and weekly reminders at local clock times, even when Mamiro stays closed for more than a week. Only doses with the same original time and reminder time share a notification. Snoozing creates a separate one-time reminder and leaves the regular schedule in place.

Mamiro refreshes reminders on launch, on resume, after notification actions and when medicines, dose records or preferences change. Reopen Mamiro after changing time zones. If you log a dose early, Mamiro uses dated alerts for the affected weekday until the schedule refreshes, covering up to eight more weeks. The app reserves space for 60 dose requests on iOS and 450 on Android. If a schedule needs more space or includes a temporary exception, Mamiro schedules a reminder to reopen the app before coverage runs out.

| Situation | What happens |
| --- | --- |
| More than an hour early | Mamiro asks for confirmation before recording the dose. |
| More than 30 minutes late | You can enter the actual time you took the medicine. |
| Two hours after the scheduled time | An unresolved dose becomes missed. You can still record it as taken or skipped. |
| A medicine is removed | Its reminders stop. Recorded outcomes and previous misses remain in History. |

While the app is open, the in-app alarm silences delivered notifications and plays Mamiro’s chime every two seconds when sound is enabled. Android uses the alarm volume and iOS respects Silent mode. With the app closed, single-dose notifications offer **Take**, **Snooze** and **Skip**. Grouped notifications open Mamiro for review.

- **Android** uses exact alarms when permitted. Check **Settings → Alarm access** for exact timing and full-screen access. Without exact timing, delivery can be delayed. Only the alarm can cover the lock screen. Reminders are rescheduled after a reboot.
- **iOS** uses local notifications and requests Time Sensitive delivery. System permissions, Focus and sound settings affect delivery. The full-screen alarm appears inside Mamiro.

## Development

Use [Flutter](https://docs.flutter.dev/get-started/install) 3.47.1 with Dart 3.13.1. Android builds require the Android SDK. For iOS, use macOS with Xcode and CocoaPods.

```bash
git clone git@github.com:davion-software/mamiro.git
cd mamiro
flutter doctor
flutter pub get
flutter gen-l10n
dart run build_runner build
flutter run
```

### Checks

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos --fatal-warnings
flutter test --test-randomize-ordering-seed random
flutter build apk --release
flutter build ios --release --no-codesign
```

The Android release configuration currently uses a debug signing key for internal testing. The unsigned iOS build verifies compilation. Installing on an iPhone requires signing.

### Project map

| Location | Responsibility |
| --- | --- |
| [Entry point](lib/main.dart), [bootstrap](lib/bootstrap.dart), [app](lib/app.dart) | Startup, provider overrides, router and lifecycle |
| [Core](lib/core/) | Pure Dart scheduling, dose rules, adherence and typed results |
| [Data](lib/data/) and [schema snapshots](drift_schemas/) | Drift, SQLite, repository and migrations |
| [Services](lib/services/) | Clock, IDs, local notifications and background actions |
| [Features](lib/features/) and [routing](lib/routing/) | Screens, Riverpod notifiers and GoRouter |
| [Theme](lib/theme/) and [localization](lib/l10n/) | Shared components, visual tokens, English and Spanish ARB files |
| [Tests](test/) | Unit and widget tests mirroring production code |
| [Android](android/) and [iOS](ios/) | Native app hosts, permissions and launch assets |
| [Engineering guides](.cursor/skills/) | Project conventions and checks |

Legacy SharedPreferences snapshots are imported once and removed only after a successful transaction. Drift schema v3 records whether a dose actually reduced inventory. Older records retain the previous undo behavior. Editing a schedule can still change inferred misses for past dates because schedules are not versioned.

## Notification QA

Use sample data on a test device. Run **Test alarm now**, then **Test with the app closed** and close Mamiro within ten seconds. Test alarms have no dose actions, stop after 30 seconds and give way to real reminders.

- **Android** — Check the lock screen with full-screen access enabled and disabled. Snooze one dose in a group and verify it rings again without reopening completed doses. Restart the device and check the next reminder.
- **iPhone** — The Runner target uses [Runner.entitlements](ios/Runner/Runner.entitlements) for Debug, Profile and Release. Sign with a team and provisioning profile supporting Time Sensitive notifications for `com.davionsoftware.mamiro`. Verify `com.apple.developer.usernotifications.time-sensitive` in both the profile and the signed app.

On a physical iPhone, enable notifications and Time Sensitive alerts. Choose a Focus that permits Time Sensitive notifications and leave Mamiro out of the allowed apps. Schedule the closed-app test, lock the phone and check delivery. Repeat with Time Sensitive alerts disabled. Test individual and grouped actions separately. A simulator or a Personal Team build with ordinary notifications cannot verify this behavior.

---

Internal Davion Software project. Do not distribute the code without authorization.
