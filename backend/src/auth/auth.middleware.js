import { createHash } from "node:crypto";
import { db } from "../db.js";

export async function requireAuth(req, res, next) {
  const authorization = req.get("authorization") ?? "";
  const match = /^Bearer ([a-f0-9]{64})$/i.exec(authorization);

  if (!match) {
    return res.status(401).json({ message: "Sign in to continue." });
  }

  const tokenHash = createHash("sha256").update(match[1]).digest("hex");

  const {
    rows: [user],
  } = await db.query(
    `SELECT a.id, a.full_name AS "fullName", a.phone, a.role
     FROM account_sessions AS s
     JOIN accounts AS a ON a.id = s.account_id
     WHERE s.token_hash = $1
       AND s.expires_at > CURRENT_TIMESTAMP
       AND a.is_active = TRUE`,
    [tokenHash],
  );

  if (!user) {
    return res.status(401).json({
      message: "Session is invalid or expired. Sign in again.",
    });
  }

  req.user = user;
  next();
}

export function requireOwner(req, res, next) {
  if (req.user.role !== "owner") {
    return res.status(403).json({ message: "Owner access is required." });
  }

  next();
}
