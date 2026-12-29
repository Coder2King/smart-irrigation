class AppConstants {
  // Water billing
  static const double kWaterTariff = 2.20;       // RM per m³ (SAJ/Syabas rate)
  static const String kDeviceId    = 'node_01';

  // Diagnostic thresholds
  static const double kLeakFlowThreshold = 0.5;  // L/min — above this when pump OFF = leak
  // YF-S401 rated minimum is 0.3 L/min, and real readings on this rig dip as
  // low as ~0.17 L/min while the pump is running — 0.5 was flagging normal
  // flow as a dry well. Only flag a true zero/near-zero reading.
  static const double kDryWellThreshold  = 0.1;  // L/min — below this when pump ON = dry well

  // YF-S401 flow sensor: rated operating range is 0.3–6.0 L/min. Any value
  // above this from the sensor/firmware is noise — clamp it everywhere.
  static const double kFlowMaxLpm = 6.0;

  // Firmware default FLOW_PULSES_PER_LITRE — used as the "old" calibration
  // value for the in-app flow calibration wizard until the user runs it.
  static const double kDefaultFlowPulsesPerLitre = 5880.0;

  // Soil moisture thresholds (must match field node firmware)
  static const double kSoilDryThreshold = 30.0;
  static const double kSoilWetThreshold = 70.0;

  // Water tank level alert thresholds
  static const double kTankLowThreshold      = 20.0;  // % — show warning banner
  static const double kTankCriticalThreshold = 10.0;  // % — show critical banner

  // Weather-aware irrigation
  static const double kRainSkipProbabilityThreshold = 70.0; // % — today's max rain
                                                              // probability at/above
                                                              // this skips schedules

// Firebase path helpers — all scoped under the authenticated user's UID
  static String telemetryLatest(String uid) =>
      'users/$uid/telemetry/latest';
      
  static String telemetryHistory(String uid) =>
      'users/$uid/telemetry/history';
      
  static String commands(String uid) =>
      'users/$uid/controls/thresholds'; // Updated to match your FYP logic!
      
  static String billingMonthly(String uid) =>
      'users/$uid/billing/monthly';

  static String billingDaily(String uid) =>
      'users/$uid/billing/daily';

  static String plants(String uid) =>
      'users/$uid/plants';

  static String zoneConfig(String uid) =>
      'users/$uid/config';

  static String zoneAssignments(String uid) =>
      'users/$uid/zone_assignments';

  static String onboardingConfig(String uid) =>
      'users/$uid/config';

  static String farmLocation(String uid) =>
      'users/$uid/config/location';

  static String schedules(String uid) =>
      'users/$uid/schedules';

  static String devicePairing(String code) =>
      'device_pairing/$code';

  static String fcmTokens(String uid) =>
      'users/$uid/fcm_tokens';

  static String notificationPrefs(String uid) =>
      'users/$uid/notification_prefs';

  static String calibration(String uid) =>
      'users/$uid/config/calibration';

  static String wateringHistory(String uid) =>
      'users/$uid/watering_history';
}