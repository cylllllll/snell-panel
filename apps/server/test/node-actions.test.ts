import { describe, expect, test } from "bun:test";
import type { NodeRow } from "../src/db/schema";
import { buildCommand } from "../src/lib/command";
import { canReinstallV6, canUpgradeToV6, isDirectNode } from "../src/lib/node-actions";

function node(overrides: Partial<NodeRow> = {}): NodeRow {
  return {
    id: 1,
    nodeId: "direct-node",
    nodeName: "Direct node",
    originNodeId: null,
    version: "6",
    status: "active",
    ip: "203.0.113.1",
    port: 443,
    psk: "0123456789abcdef",
    countryCode: null,
    isp: null,
    asn: null,
    tfo: true,
    enabled: true,
    ipPrefilled: true,
    portPrefilled: true,
    createdAt: 1,
    registeredAt: 1,
    ...overrides,
  };
}

describe("node action eligibility", () => {
  test("allows upgrades and updates only for direct active nodes", () => {
    expect(canUpgradeToV6(node({ version: "5" }))).toBe(true);
    expect(canReinstallV6(node())).toBe(true);
    expect(isDirectNode(node())).toBe(true);

    expect(canUpgradeToV6(node({ version: "5", originNodeId: "direct-node" }))).toBe(false);
    expect(canReinstallV6(node({ originNodeId: "direct-node" }))).toBe(false);
    expect(isDirectNode(node({ originNodeId: "direct-node" }))).toBe(false);
    expect(canUpgradeToV6(node({ version: "5", status: "pending" }))).toBe(false);
    expect(canReinstallV6(node({ status: "pending" }))).toBe(false);
  });

  test("builds a V6 update command without install-time IP or port overrides", () => {
    const command = buildCommand({
      apiUrl: "https://panel.example.com",
      node: node(),
      token: "one-time-token",
      version: "6",
      snellVersion: "v6.0.0rc",
      action: "reinstall",
    });

    expect(command).toContain("/install.sh) reinstall");
    expect(command).toContain("--snell-version v6.0.0rc");
    expect(command).not.toContain("--ip ");
    expect(command).not.toContain("--port ");
  });
});
