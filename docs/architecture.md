```mermaid
graph TB
    subgraph UIIso["UI isolate"]
        subgraph UI
            HomeScreen:::ui
            ChartScreen:::ui
            SettingsScreen:::ui
        end

        subgraph Riverpod["Riverpod (core/providers + features/active_charge)"]
            activeChargeProvider:::provider
            liveFlowProvider:::provider
            semsClientProvider:::provider
            chargepointServiceProvider:::provider
            notificationServiceProvider:::provider
            chargeDaoProvider:::provider
            chargeListProvider:::provider
            chartDataProvider:::provider
            ActiveChargeNotifier:::notifier
            LiveFlowNotifier:::notifier
            activeChargeProvider -. creates .-> ActiveChargeNotifier
            liveFlowProvider -. creates .-> LiveFlowNotifier
        end

        subgraph UIServices["core/services (UI instances)"]
            SemsClient
            ChargepointService
            NotificationService
        end

        DB[("SQLite (Drift)")]
    end

    subgraph SvcIso["Foreground service isolate (dataSync)"]
        ChargeTaskHandler
        ChargeSessionTracker
        SvcChargepoint["ChargepointService"]
        SvcSems["SemsClient (own instance)"]
        SvcNotification["NotificationService"]
    end

    subgraph JobIso["WorkManager job isolate"]
        SyncJob["runBackgroundTask (features/sync)"]
        BatteryRatingService
        SheetsService
    end

    Prefs[("SharedPreferences")]
    Secure[("Secure storage: SEMS token")]
    SEMS["SEMS Cloud API"]
    Google["Google Sheets API"]
    OS["Android OS"]

    HomeScreen --> activeChargeProvider
    HomeScreen --> chargeListProvider
    HomeScreen --> liveFlowProvider
    ChartScreen --> chartDataProvider
    SettingsScreen -. read test connection .-> semsClientProvider

    semsClientProvider -. creates .-> SemsClient
    chargepointServiceProvider -. creates .-> ChargepointService
    notificationServiceProvider -. initialized in main .-> NotificationService
    chargeDaoProvider -. wraps .-> DB

    chargeListProvider -- watchCharges() --> chargeDaoProvider
    chartDataProvider -- getChartData() --> chargeDaoProvider

    LiveFlowNotifier -- "fetchStationFlow() / 60s, only while not tracking" --> chargepointServiceProvider
    ActiveChargeNotifier -- "ChargeSessionTracker.start()" --> chargepointServiceProvider
    ActiveChargeNotifier -- "schedule / cancel unplug timer" --> notificationServiceProvider
    ActiveChargeNotifier -- "storePendingCharge() -> insertCharge()" --> chargeDaoProvider
    ActiveChargeNotifier -- "push(flow)" --> LiveFlowNotifier

    ActiveChargeNotifier -- "sendDataToTask: stop / sync" --> ChargeTaskHandler
    ChargeTaskHandler -- "sendDataToMain: update / error / finished" --> ActiveChargeNotifier

    ChargeTaskHandler -- "poll()" --> ChargeSessionTracker
    ChargeSessionTracker --> SvcChargepoint
    ChargeTaskHandler -- "stopCharge()" --> SvcChargepoint
    SvcChargepoint --> SvcSems
    ChargeTaskHandler -- "live notification / session complete" --> SvcNotification

    ChargeSessionTracker -- "ActiveSession (each poll), FinishedCharge (pending JSON)" --> Prefs
    ActiveChargeNotifier -- "read ActiveSession, remove pending" --> Prefs

    SemsClient -- "token, last login (reauth re-reads)" --> Secure
    SvcSems -- "token, last login (reauth re-reads)" --> Secure
    SemsClient -- HTTPS --> SEMS
    SvcSems -- HTTPS --> SEMS
    ChargepointService -- delegates all calls --> SemsClient
    NotificationService -- "schedule / cancel" --> OS
    SvcNotification -- "show / cancel" --> OS
    ChargeTaskHandler -- "updateService / stopService" --> OS

    SettingsScreen -- "requestSync()" --> SyncJob
    ChargeTaskHandler -- "requestSync() at charge end" --> SyncJob
    SyncJob -- "storePendingCharge()" --> DB
    SyncJob -- "daily only" --> BatteryRatingService
    SyncJob --> SheetsService
    BatteryRatingService -- "SOC curve" --> SEMS
    BatteryRatingService -- "rating, unsynced" --> DB
    SheetsService -- "upsert rows by session ID" --> Google
    SheetsService -- "mark synced" --> DB

    classDef ui fill:#90EE90,stroke:#555
    classDef provider fill:#FFFFE0,stroke:#555
    classDef notifier fill:#ADD8E6,stroke:#555
```

### Notes

**Three isolates** — the UI isolate owns Riverpod. It and the WorkManager job isolate each open the Drift DB. The Android foreground service (`dataSync`, via `flutter_foreground_task`) runs `ChargeTaskHandler` in its own isolate with its own `SemsClient`, `ChargepointService` and `NotificationService`; it cannot use providers or the DB. They talk through `sendDataToTask` (`TaskCommand`: `stop`, `sync`) and `sendDataToMain` (`TaskEvent`: `update`, `error`, `finished`, JSON payloads).

**SemsClient** — MD5+SHA256 auth. The session is shared by both isolates through the token in secure storage. Reauth is single-flight: it re-reads the stored token and only logs in if none is usable. Only `C0602` and HTTP 401 count as auth errors. The last-login timestamp is persisted, so a 5 min backoff after a re-login (throws `ReloginBackoffException`) applies across isolates.

**ChargeTaskHandler** — polls every `kPrefPollingIntervalSeconds` (15 s to 1 h) while a persisted `ActiveSession` exists; stops itself if there is none. Each poll updates the live notification and sends `update`; errors are sent as `error` and backoff skips polls. On `stop` it calls `stopCharge()` and polls again. When finished it cancels the unplug timer, shows the session-complete notification, sends `finished` and stops the service.

**ChargeSessionTracker / charge_session.dart** — `ChargeSessionTracker.start()` validates charger status and persists the `ActiveSession` in SharedPreferences. `poll()` returns `SessionUpdated` while charging. Otherwise it fetches the latest charge log, saves a `FinishedCharge` as pending JSON, clears the active session and returns `SessionFinished`. Restarts resume from the persisted session.

**ActiveChargeNotifier** — UI state fed by service messages, restored from SharedPreferences on start; starts or resyncs the service (`resumeService`). On startup and on `finished` it calls `storePendingCharge()` (locked; `dao.insertCharge` then removes the pending key). The background job also calls it, for charges that end while the app is closed. A unique index on `startTime` makes the second insert a no-op. The UI re-reads charges on resume, because Drift streams do not see writes from another isolate.

**LiveFlowNotifier** — polls `fetchStationFlow()` every 60 s only while no charge is tracked; during a charge it takes flows pushed from `update` messages.

**Sync job (`features/sync/sync_job.dart`)** — every trigger enqueues the same unique one-off work (`charge-sync`, network required, `replace`), so two syncs never run at once. Triggers are the end of a charge, "Sync now" in settings and the daily periodic job, which only enqueues it with `rate: true`. The job stores the pending charge, rates if asked, then syncs. On failure it returns `false`, so WorkManager retries with backoff. The last outcome is kept in SharedPreferences and shown in settings.

**SheetsService** — writes all rows with `syncedToSheets = false`. It reads the Session ID column first, updates rows it finds and appends the others, so a retry adds no duplicates. Charges without a session ID use `charge-<id>`. The spreadsheet is created on first sync; if it is gone (404), its ID is dropped and all charges are marked unsynced for the retry.

**google_access.dart** — the user grants the `drive.file` scope once in settings, which covers only files this app created. Android identifies the app by package name and signing key, so there is no client ID in the code. The job gets access tokens without UI.

**BatteryRatingService** — reads the one-minute SOC curve of the day the charge ended. The first value after the end that is at least 99% gives `friendly`, at most 11% gives `unfriendly`. Otherwise it counts an attempt, up to 10. A new rating marks the charge unsynced, so the next sync updates its row.
