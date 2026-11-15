/**
 * Unit checks for VPN risk evaluation (no network).
 * Run: node functions/scripts/testVpnRisk.js
 */
const assert = require("assert");
const { evaluateVpnRisk } = require("../lib/vpnRisk");

function check(name, fn) {
  fn();
  console.log(`ok - ${name}`);
}

check("vpn flag locks", () => {
  const r = evaluateVpnRisk({ isVpn: true, ipCountry: "NG", gpsCountryIso: "NG" });
  assert.strictEqual(r.vpnSuspected, true);
  assert.ok(r.reasons.includes("vpn_flag"));
});

check("gps/ip mismatch locks", () => {
  const r = evaluateVpnRisk({
    isVpn: false,
    ipCountry: "US",
    gpsCountryIso: "NG",
  });
  assert.strictEqual(r.vpnSuspected, true);
  assert.ok(r.reasons.includes("gps_ip_country_mismatch"));
});

check("matching clear network passes", () => {
  const r = evaluateVpnRisk({
    isVpn: false,
    isProxy: false,
    isTor: false,
    isHosting: true,
    ipCountry: "NG",
    gpsCountryIso: "NG",
  });
  assert.strictEqual(r.vpnSuspected, false);
});

check("hosting alone without mismatch does not lock", () => {
  const r = evaluateVpnRisk({
    isHosting: true,
    ipCountry: "GB",
    gpsCountryIso: "GB",
  });
  assert.strictEqual(r.vpnSuspected, false);
});

console.log("All vpnRisk checks passed.");
