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

    Prefs[("SharedPreferences")]
    Secure[("Secure storage: SEMS token")]
    SEMS["SEMS Cloud API"]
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

    classDef ui fill:#90EE90,stroke:#555
    classDef provider fill:#FFFFE0,stroke:#555
    classDef notifier fill:#ADD8E6,stroke:#555
```

### Notes

**Two isolates** — the UI isolate owns Riverpod and the Drift DB. The Android foreground service (`dataSync`, via `flutter_foreground_task`) runs `ChargeTaskHandler` in its own isolate with its own `SemsClient`, `ChargepointService` and `NotificationService`; it cannot use providers or the DB. They talk through `sendDataToTask` (`TaskCommand`: `stop`, `sync`) and `sendDataToMain` (`TaskEvent`: `update`, `error`, `finished`, JSON payloads).

**SemsClient** — MD5+SHA256 auth. The session is shared by both isolates through the token in secure storage. Reauth is single-flight: it re-reads the stored token and only logs in if none is usable. Only `C0602` and HTTP 401 count as auth errors. The last-login timestamp is persisted, so a 5 min backoff after a re-login (throws `ReloginBackoffException`) applies across isolates.

**ChargeTaskHandler** — polls every `kPrefPollingIntervalSeconds` (15 s to 1 h) while a persisted `ActiveSession` exists; stops itself if there is none. Each poll updates the live notification and sends `update`; errors are sent as `error` and backoff skips polls. On `stop` it calls `stopCharge()` and polls again. When finished it cancels the unplug timer, shows the session-complete notification, sends `finished` and stops the service.

**ChargeSessionTracker / charge_session.dart** — `ChargeSessionTracker.start()` validates charger status and persists the `ActiveSession` in SharedPreferences. `poll()` returns `SessionUpdated` while charging. Otherwise it fetches the latest charge log, saves a `FinishedCharge` as pending JSON, clears the active session and returns `SessionFinished`. Restarts resume from the persisted session.

**ActiveChargeNotifier** — UI state fed by service messages, restored from SharedPreferences on start; starts or resyncs the service (`resumeService`). On startup and on `finished` it calls `storePendingCharge()` (locked; `dao.insertCharge` then removes the pending key). It is the only writer of the DB.

**LiveFlowNotifier** — polls `fetchStationFlow()` every 60 s only while no charge is tracked; during a charge it takes flows pushed from `update` messages.

**BatteryRatingService** — stub; not wired to anything. The daily WorkManager job (`callbackDispatcher` in `main.dart`) is an empty placeholder.
