const { onValueWritten } = require("firebase-functions/v2/database");
const { initializeApp } = require("firebase-admin/app");
const { getDatabase } = require("firebase-admin/database");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

const REGION = "asia-southeast1";
const DB_INSTANCE = "YOUR_PROJECT-default-rtdb";

// Mirrors lib/constants/app_constants.dart
const DRY_WELL_THRESHOLD = 0.5;   // L/min — pump ON but flow below this = dry well
const LEAK_FLOW_THRESHOLD = 0.5;  // L/min — pump OFF but flow above this = leak
const TANK_LOW_THRESHOLD = 20.0;  // %
const TANK_CRITICAL_THRESHOLD = 10.0; // %

function toNumber(value) {
  if (value === null || value === undefined) return 0;
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

function toBool(value) {
  if (typeof value === "boolean") return value;
  if (typeof value === "number") return value === 1;
  if (typeof value === "string") return value.toLowerCase() === "true";
  return false;
}

// Tank status mirrors TelemetryModel.isTankLow / isTankCritical, collapsed
// into one of "ok" | "low" | "critical" so we only alert on escalation.
function tankStatus(tankLevelPct) {
  if (tankLevelPct === null || tankLevelPct === undefined) return "ok";
  const pct = toNumber(tankLevelPct);
  if (pct < TANK_CRITICAL_THRESHOLD) return "critical";
  if (pct < TANK_LOW_THRESHOLD) return "low";
  return "ok";
}

exports.onTelemetryWritten = onValueWritten(
  {
    ref: "/users/{uid}/telemetry/latest",
    instance: DB_INSTANCE,
    region: REGION,
  },
  async (event) => {
    const telemetry = event.data.after.val();
    if (!telemetry) return;

    const uid = event.params.uid;
    const db = getDatabase();

    const pump1 = toBool(telemetry.pump1_state);
    const pump2 = toBool(telemetry.pump2_state);
    const flow1 = toNumber(telemetry.flow1_lpm);
    const flow2 = toNumber(telemetry.flow2_lpm);
    const tankPct = telemetry.tank_level_pct;

    const currentState = {
      dryWell1: pump1 && flow1 < DRY_WELL_THRESHOLD,
      dryWell2: pump2 && flow2 < DRY_WELL_THRESHOLD,
      leak1: !pump1 && flow1 > LEAK_FLOW_THRESHOLD,
      leak2: !pump2 && flow2 > LEAK_FLOW_THRESHOLD,
      tank: tankStatus(tankPct),
    };

    const lastStateRef = db.ref(`users/${uid}/alerts/lastState`);
    const lastState = (await lastStateRef.get()).val() || {};

    const messages = [];
    if (currentState.dryWell1 && !lastState.dryWell1) {
      messages.push({
        title: "Dry Well Alert — Zone 1",
        body: "Pump 1 ON but no flow — possible dry well or pipe fault.",
      });
    }
    if (currentState.dryWell2 && !lastState.dryWell2) {
      messages.push({
        title: "Dry Well Alert — Zone 2",
        body: "Pump 2 ON but no flow — possible dry well or pipe fault.",
      });
    }
    if (currentState.leak1 && !lastState.leak1) {
      messages.push({
        title: "Leak Alert — Zone 1",
        body: "Pump 1 OFF but flow detected — possible pipe leak.",
      });
    }
    if (currentState.leak2 && !lastState.leak2) {
      messages.push({
        title: "Leak Alert — Zone 2",
        body: "Pump 2 OFF but flow detected — possible pipe leak.",
      });
    }

    // Only alert when the tank status escalates (ok -> low -> critical), not
    // when it improves, and not while it stays at the same severity.
    const tankRank = { ok: 0, low: 1, critical: 2 };
    if (tankRank[currentState.tank] > tankRank[lastState.tank || "ok"]) {
      if (currentState.tank === "critical") {
        messages.push({
          title: "Tank Critically Low",
          body: `Water tank critically low (${toNumber(tankPct).toFixed(0)}%) — refill immediately.`,
        });
      } else if (currentState.tank === "low") {
        messages.push({
          title: "Tank Running Low",
          body: `Water tank running low (${toNumber(tankPct).toFixed(0)}%) — consider refilling.`,
        });
      }
    }

    await lastStateRef.set(currentState);

    if (messages.length === 0) return;

    const pushEnabledSnap = await db.ref(`users/${uid}/notification_prefs/push_enabled`).get();
    if (pushEnabledSnap.val() === false) return;

    const tokensSnap = await db.ref(`users/${uid}/fcm_tokens`).get();
    const tokens = Object.keys(tokensSnap.val() || {});
    if (tokens.length === 0) return;

    const invalidTokens = new Set();
    for (const message of messages) {
      const response = await getMessaging().sendEachForMulticast({
        tokens,
        notification: { title: message.title, body: message.body },
      });
      response.responses.forEach((result, i) => {
        if (!result.success && result.error?.code === "messaging/registration-token-not-registered") {
          invalidTokens.add(tokens[i]);
        }
      });
    }

    if (invalidTokens.size > 0) {
      const updates = {};
      for (const token of invalidTokens) {
        updates[`users/${uid}/fcm_tokens/${token}`] = null;
      }
      await db.ref().update(updates);
    }
  }
);
