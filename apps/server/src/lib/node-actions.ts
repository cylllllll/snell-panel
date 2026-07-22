import type { NodeRow } from "../db/schema";

type NodeActionState = Pick<NodeRow, "originNodeId" | "status" | "version">;

export function isDirectNode(node: Pick<NodeRow, "originNodeId">): boolean {
  return node.originNodeId === null;
}

export function canUpgradeToV6(node: NodeActionState): boolean {
  return isDirectNode(node) && node.status === "active" && node.version === "5";
}

export function canReinstallV6(node: NodeActionState): boolean {
  return isDirectNode(node) && node.status === "active" && node.version === "6";
}
