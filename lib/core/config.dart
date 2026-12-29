const kDefaultStationId = String.fromEnvironment('STATION_ID');
const kDefaultChargerSn = String.fromEnvironment('CHARGER_SN');
const kDefaultProductModel = 'GW22K-HCA';

// SharedPreferences keys
const kPrefStationId = 'station_id';
const kPrefChargerSn = 'charger_sn';
const kPrefProductModel = 'product_model';
const kPrefPollingIntervalSeconds = 'polling_interval_seconds';
const kPrefDefaultUnplugMinutes = 'default_unplug_minutes';
const kPrefActiveSession = 'active_charge_session';
const kPrefPendingCharge = 'pending_charge';
const kPrefSpreadsheetId = 'sheets_spreadsheet_id';
const kPrefSyncStatus = 'sheets_sync_status';
const kPrefUnplugTimerEndMs = 'active_charge_unplug_timer_end_ms';

// FlutterSecureStorage keys
const kSecureSemsUsername = 'sems_username';
const kSecureSemsPassword = 'sems_password';
const kSecureSemsToken = 'sems_token';
const kSecureSemsLastLoginMs = 'sems_last_login_ms';
