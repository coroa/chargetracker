# Charge Tracker — Flutter App Design Document

## Overview

A personal Android/iOS app to track EV charging sessions at a neighbor's GoodWe SEMS charge point. Connects to the SEMS cloud API to monitor active sessions, stores charge history locally (synced to Google Sheets), and provides energy usage charts.

---

## Tech Stack

| Concern | Package | Version |
|---|---|---|
| UI framework | Flutter | latest stable |
| State management | `riverpod` + `flutter_riverpod` | ^2.x |
| Local database | `drift` (SQLite) | ^2.x |
| HTTP client | `dio` | ^5.x |
| Background service | `flutter_foreground_task` | ^8.x |
| Notifications | `flutter_local_notifications` | ^17.x |
| Google Sheets sync | `googleapis` + `google_sign_in` | latest |
| Charts | `fl_chart` | ^0.68 |
| Secure storage | `flutter_secure_storage` | ^9.x |
| Settings persistence | `shared_preferences` | ^2.x |
| Screen wakelock | `wakelock_plus` | latest |
| Background jobs | `workmanager` | latest |

---

## Project Structure

```
lib/
├── main.dart
├── app.dart                          # MaterialApp, routing, ProviderScope
├── core/
│   ├── database/
│   │   ├── database.dart             # Drift database definition
│   │   └── charge_dao.dart           # Queries
│   ├── services/
│   │   ├── sems_client.dart          # Auth + raw HTTP (token, signature)
│   │   ├── chargepoint_service.dart  # Domain API calls
│   │   ├── polling_service.dart      # Active session polling logic
│   │   ├── battery_rating_service.dart  # Post-charge battery friendliness
│   │   ├── notification_service.dart
│   │   └── sheets_service.dart       # Google Sheets sync
│   └── models/
│       ├── charge_snapshot.dart
│       └── charge_log_entry.dart
├── features/
│   ├── history/
│   │   ├── history_screen.dart
│   │   ├── history_filter_bar.dart
│   │   └── charge_list_tile.dart
│   ├── active_charge/
│   │   ├── active_charge_screen.dart
│   │   └── active_charge_provider.dart
│   └── charts/
│       ├── chart_screen.dart
│       └── chart_provider.dart
└── settings/
    └── settings_screen.dart
```

---

## Data Model

### Drift Table: `charges`

```dart
class Charges extends Table {
  IntColumn      get id              => integer().autoIncrement()();
  DateTimeColumn get startTime       => dateTime()();
  DateTimeColumn get endTime         => dateTime()();
  RealColumn     get energyKwh       => real()();        // currentChargeQuantity
  RealColumn     get peakPowerKw     => real()();        // max pevChar seen during polling
  IntColumn      get durationMinutes => integer()();     // chargeTimeLength
  TextColumn     get sessionId       => text()();        // chargeSerialNumber
  RealColumn     get homeBatStartSoc  => real()();        // home battery SOC at charge start
  RealColumn     get homeBatEndSoc    => real()();        // home battery SOC at charge end
  TextColumn     get batteryRating   => text()();        // 'friendly' | 'unfriendly' | 'unknown'
  IntColumn      get ratingAttempts  => integer().withDefault(const Constant(0))();  // max 10
  BoolColumn     get syncedToSheets  => boolean().withDefault(const Constant(false))();
}
```

`batteryRating` is initially stored as `'unknown'` and updated asynchronously after the charge ends (see Battery Rating Service).

---

## SEMS API Integration

### App Settings (pre-configured with defaults, user-editable)

Stored in `shared_preferences`:

| Setting key | Default value | Description |
|---|---|---|
| `station_id` | build value `STATION_ID` | SEMS plant/station ID |
| `charger_sn` | build value `CHARGER_SN` | Charge pile serial number |
| `product_model` | `GW22K-HCA` | Charger product model (used for stop command) |
| `polling_interval_seconds` | `30` | Min 15 |
| `default_unplug_minutes` | `90` | Default unplug timer |
| `sheets_spreadsheet_id` | (empty) | Auto-created on first sync if unset |

Credentials stored in `flutter_secure_storage`:

| Key | Description |
|---|---|
| `sems_username` | SEMS account email |
| `sems_password` | SEMS account password (plaintext; hashed on use) |
| `sems_token` | JSON-serialized token object from last login |

### Hardcoded constants

```dart
const kBaseUrl  = 'https://eu-gateway.semsportal.com/web/sems/sems-plant/api';
const kLoginUrl = 'https://semsplus.goodwe.com/web/sems/sems-user/api/v1/auth/cross-login';
```

---

### Authentication (`sems_client.dart`)

**Login** — POST to `kLoginUrl` with headers `Currentlang: en`, `Neutral: 0`:

```json
{
  "account": "<username>",
  "pwd": "<base64(md5(password))>",
  "agreement": 1,
  "isLocal": false,
  "isChinese": false
}
```

Response `data` is the full token object. Persist it in `flutter_secure_storage` under `sems_token`.

**Per-request headers** on every subsequent call:

```
token:        <JSON.stringify(tokenObject)>
X-Signature:  <base64(sha256("{ts}@{uid}@{token}") + "@" + ts)>
Currentlang:  en
Neutral:      0
```

where `ts = DateTime.now().millisecondsSinceEpoch`. Signature recomputed fresh per request.

Re-login automatically on auth error, then retry once. Surface error to user if re-login fails.

---

### Charger status endpoint — `getLastCharge`

```
GET {kBaseUrl}/v1/chargePile/getLastCharge?chargeSn={chargerSn}&pwId={stationId}
```

**Status states** (`data.chargeLog.status`):

| Value | Meaning |
|---|---|
| `0` | Idle — no car connected |
| `1` | Car connected, not charging |
| `2` | Charging active |

**Response fields used during polling**:

| Field | Present when | Maps to |
|---|---|---|
| `status` | always | state machine |
| `currentChargeQuantity` | status 1, 2 | live kWh total |
| `chargeTimeLength` | status 1, 2 | duration in minutes |
| `pevChar` | status 2 | current power in kW |

When status drops `2 → 0`, the payload resets. Final session data fetched from charge log.

---

### Station flow endpoint — live battery SOC

```
GET {kBaseUrl}/stations/flow?stationId={stationId}
```

Response field used: `data.soc` (integer, 0–100).

Called on every poll alongside `getLastCharge`. Provides live SOC for the foreground notification and to record `startSoc` / `endSoc`.

---

### Charge log endpoint — `queryChargeLogList`

POST `{kBaseUrl}/v1/chargePile/queryChargeLogList`:

```json
{
  "sn": "<chargerSn>",
  "startTime": "<today 00:00:00>",
  "endTime": "<now>",
  "pageNum": 1,
  "pageSize": 5
}
```

Returns `data.dataList` — most recent first. Use `dataList[0]` after session end. Fields used:

| Field | Used for |
|---|---|
| `chargeSerialNumber` | session ID |
| `chargeStartTime` | start timestamp |
| `chargeEndTime` | end timestamp |
| `currentChargeQuantity` | final kWh |
| `chargeTimeLength` | final duration (minutes) |

(`chargeEndCause` is ignored — always reads `abnormal_stop` regardless of actual cause.)

---

### Power curve endpoint — battery rating

POST `{kBaseUrl}/v1/hems/power/statisticsAndPreV2`:

```json
{
  "stationId": "<stationId>",
  "items": ["soc"],
  "timeScale": 1,
  "timeZone": -1,
  "startTime": "<date 00:00:00>",
  "endTime": "<date 23:59:59>"
}
```

Returns a time series of SOC values at 5-minute resolution. Used only by `battery_rating_service.dart` after charge completion.

---

### Stop charge endpoint

```
POST https://eu-gateway.semsportal.com/web/sems/sems-remote/api/ev-charger/stopCharge
```

Note: different base URL (`sems-remote`, not `sems-plant`). Same auth headers apply.

Payload (hardcoded values, `productModel` is fixed for this charger):

```json
{
  "sn": "<chargerSn>",
  "plantId": "<stationId>",
  "productModel": "GW22K-HCA"
}
```

Called when user taps "Stop charging". After a successful response, continue polling normally — the polling loop detects the resulting `status` transition and handles session save/notification as usual. Do not save partial data manually; let the normal end-of-session flow handle it.

---

### Domain models

```dart
class ChargeSnapshot {
  final int status;           // 0/1/2
  final double energyKwh;     // currentChargeQuantity
  final int durationMinutes;  // chargeTimeLength
  final double powerKw;       // pevChar
}

class StationFlow {
  final double soc;           // data.soc
}

class ChargeLogEntry {
  final String serialNumber;
  final DateTime startTime;
  final DateTime endTime;
  final double energyKwh;
  final int durationMinutes;
}

enum BatteryRating { friendly, unfriendly, unknown }
```

---

## Polling Service

Each poll cycle calls **both** `getLastCharge` and `stations/flow` in parallel.

1. User taps **"Start tracking"**
2. Fetches `ChargeSnapshot` + `StationFlow` — if `status != 2`, shows error snackbar and aborts
3. Records `startSoc` from first `StationFlow` response
4. Starts `flutter_foreground_task` (Android) / enables `WakelockPlus` (iOS)
5. Every **30 seconds**: fetches both endpoints in parallel, updates live UI
6. Tracks `maxPowerKw` across polls for `peakPowerKw`
7. On `status` transition `2 → 0` or `2 → 1`:
   - Records `endSoc` from the transitional `StationFlow` response
   - Calls `fetchLatestChargeLog()` for authoritative session data
   - Cancels unplug timer notification
   - Appends row to Google Sheets
   - Fires session-complete notification
   - Stops foreground service / releases wakelock
   - Saves completed row to Drift with `batteryRating = 'unknown'` (rated later by daily job)

### Foreground notification (Android)

Updated every poll:

```
⚡ Charging in progress
7.3 kWh · 2h 14min · 11.0 kW · 🏠🔋 67%
```

The `🏠🔋 67%` is the live **home** battery SOC from `stations/flow`. The 🏠 prefix distinguishes it from a car/EV battery SOC reading.

### iOS

No foreground service equivalent. `WakelockPlus` keeps screen on during active sessions. Limitation documented in the UI.

---

## Battery Rating Service (`battery_rating_service.dart`)

Runs as a **daily background job** via the `workmanager` package. Not time-critical — ratings may appear a day or more after the charge.

**Scheduling:** registered on app launch as a periodic `WorkManager` task with a 24h interval (if not already registered).

**Job logic:**

1. Query Drift for all rows where `batteryRating = 'unknown'` and `ratingAttempts < 10`
2. For each unrated row:
   - Fetch the SOC power curve for the charge end date via `statisticsAndPreV2`
   - Slice the time series to start from `chargeEndTime`
   - Scan forward:
     - SOC reaches **≥ 99%** before **≤ 11%** → `friendly`
     - SOC reaches **≤ 11%** before **≥ 99%** → `unfriendly`
     - Neither threshold hit within the day → increment `ratingAttempts`, try again on next daily run
     - After 10 failed attempts → leave as `unknown` permanently (stop retrying)
3. Update the DB row with the resolved rating
4. Update the corresponding Google Sheets cell via `values.update()`

The history list tile shows a neutral indicator while `unknown`, updates automatically when Drift emits the change.

---

## Unplug Timer

- Optional duration picker shown on "Start tracking" screen
- Default duration pre-filled from settings
- Implemented as a scheduled `flutter_local_notifications` notification
- **Automatically cancelled when the charge session ends** (via `flutterLocalNotificationsPlugin.cancel(kUnplugTimerNotificationId)`)
- Also cancellable manually from the active charge screen
- Notification text: `"⚡ Time to unplug! Check your charge."`

---

## Screens

### 1. History Screen (home)

- Persistent header card showing **live home battery SOC** (🏠🔋 NN%), refreshed every 60 seconds via `stations/flow`. Shown even when no charge is active so the user can glance at the home battery state at any time. Polling starts when the screen becomes visible (`initState` / `onResume`) and stops when it is hidden or backgrounded (`dispose` / `onPause`) — no background activity.
- `ListView`, most recent first
- Each tile: date, duration (min), kWh, peak kW, start→end home battery SOC, battery rating badge
- Filter bar: month picker or custom date range
- FAB: **"+ Track Charge"**
- Pull-to-refresh triggers pending Sheets sync

### 2. Active Charge Screen

- Live stats: power (kW), energy (kWh), elapsed time, home battery SOC (🏠🔋 NN%)
- Unplug timer countdown + cancel button (if set)
- **"Stop charging"** button — calls `stopCharge` endpoint, then shows a spinner while continuing to poll for the `status` transition. The normal end-of-session flow (charge log fetch, DB save, notification) handles the rest. Button disabled while stop request is in flight.
- Auto-navigates to History on session end

### 3. Charts Screen

- Toggle: **per week** / **per month**
- `fl_chart` line chart of total kWh per period
- Data: Drift query `SELECT SUM(energy_kwh), strftime(...) FROM charges GROUP BY period`

### 4. Settings Screen

- SEMS credentials: username + password
- Station ID, Charger SN, and Product Model (pre-filled with defaults, editable)
- **"Test connection"** button
- Google account: sign-in/out, spreadsheet ID (or auto-create on first sync)
- Default unplug timer duration
- Polling interval (default 30s, min 15s)
- Manual **"Sync to Sheets"** button

---

## Google Sheets Sync

- Auth: `google_sign_in`, scope `https://www.googleapis.com/auth/drive.file` (only files the app created)
- Sheet name: `Charges`
- Columns: `Date | Duration (min) | Energy (kWh) | Peak Power (kW) | Home Bat. Start (%) | Home Bat. End (%) | Battery Rating | Session ID`
- Append via `sheets.spreadsheets.values.append()` on session end
- Battery rating column updated in-place when rating resolves (via `sheets.spreadsheets.values.update()` on the specific cell)
- If no spreadsheet ID is set, create a new spreadsheet on first sync and persist its ID
- On sync failure: row stays `synced_to_sheets = false`, retried on next manual sync or app launch

---

## State Management (Riverpod)

```dart
final chargeListProvider    = StreamProvider.family<List<Charge>, DateFilter>(...);
final activeSessionProvider = StateNotifierProvider<ActiveSessionNotifier, AsyncValue<ActiveSessionState?>>(...);
final chartDataProvider     = FutureProvider.family<List<ChartPoint>, ChartPeriod>(...);
final settingsProvider      = StateNotifierProvider<SettingsNotifier, AppSettings>(...);

// Active session state bundles both poll results
class ActiveSessionState {
  final ChargeSnapshot snapshot;
  final double batterySoc;
  final double maxPowerKw;
  final double startSoc;
}
```

---

## Notifications

| Channel ID | Trigger | Content |
|---|---|---|
| `session_complete` | charge ends | final kWh + duration |
| `unplug_reminder` | timer expires | "Time to unplug!" |

Permission requested on first launch via `permission_handler`.

---

## Error Handling

- `status != 2` on start: snackbar, no service started
- Poll failure: retry up to 3×, then stop gracefully, save last known snapshot
- Auth error during poll: re-login once automatically, retry, surface to user if still failing
- Battery rating fetch failure: leave as `unknown`, do not retry automatically
- Sheets sync failure: silently mark unsynced, retry later

---

## Out of Scope (v1)

- Cost / tariff tracking
- Multiple charge points
- CSV export
- Server-side polling backend (would resolve iOS limitation)
- Web or desktop version
