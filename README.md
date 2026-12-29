# ChargeTracker

Android app for tracking EV charging sessions via a GoodWe SEMS inverter/charger setup. Polls the SEMS cloud API to record session energy, duration, and home battery state, and shows live PV/load/EV power flow on the home screen.

## Features

- **Live flow panel** — real-time PV generation, house load, home battery SOC, and EV charging power, refreshed every 60 s
- **Active session tracking** — start/stop charging from the app; foreground notification shows live energy, power, and duration
- **Unplug reminder** — optional timer that fires a notification when it's time to unplug
- **Charge history** — local SQLite database of completed sessions with energy, duration, peak power, and start/end battery SOC
- **Charts** — weekly/monthly energy charts
- **Google Sheets sync** — optional; copies all charges to a spreadsheet in your own Google Drive after each charge and once a day
- **Battery rating** — rates each charge by whether the home battery is next full (friendly) or empty (unfriendly)
- **Auth backoff** — detects SEMS session conflicts and backs off for 5 minutes rather than hammering the server

## Setup

1. Open **Settings** and enter your SEMS credentials (username and password), station ID, charger serial number, and product model.
2. These are stored in the device's secure storage and shared preferences.
3. Optionally tap **Connect Google account** to sync charges to a spreadsheet. The app can only access files it created.
4. Tap **Track Charge** on the home screen to begin a session.

## Architecture

See [`docs/architecture.md`](docs/architecture.md) for a component diagram. Key layers:

| Layer | Description |
|---|---|
| `core/services` | `SemsClient` (HTTPS + auth), `ChargepointService` (domain façade), `NotificationService` |
| `core/providers` | Riverpod providers wiring services to UI |
| `features/active_charge` | `ChargeTaskHandler` — foreground service that polls SEMS during a charge and finalises it; `ChargeSessionTracker` — persisted session state; `ActiveChargeNotifier` — UI state fed by the service, writes completed sessions to the DB; `LiveFlowNotifier` — home screen flow panel (polls only while no charge is tracked) |
| `features/sync` | Background job: stores pending charges, rates them and syncs them to Google Sheets |
| `features/history` | Home screen, charge list, filter bar |
| `features/charts` | Weekly/monthly bar charts |

## Building

Builds are signed with your own key. Create `android/key.properties` (ignored by git):

```properties
storeFile=/absolute/path/to/keystore.jks
storePassword=...
keyAlias=...
keyPassword=...
```

```sh
flutter pub get
flutter run                  # debug on connected device
flutter build apk --release  # release APK
```

To preset your charger, put its values into `mise.local.toml` (ignored by git) and run `mise run build`. `mise run build-public` leaves them out. Preset values can be read from the APK, so share only the public build.

```toml
[env]
STATION_ID = "..."
CHARGER_SN = "..."
```

The Google sync needs a Google Cloud project with the Sheets API enabled and an Android OAuth client for the app ID and the SHA-1 of your key. No client ID goes into the code.

Requires Flutter 3.x and Android SDK with a connected device or emulator.
