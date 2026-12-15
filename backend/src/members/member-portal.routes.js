import { Router } from "express";
import { db } from "../db.js";
import { requireAuth } from "../auth/auth.middleware.js";
import { musicRouter } from "../music/music.routes.js";
import { randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";

export const memberPortalRouter = Router();

memberPortalRouter.use(requireAuth, (req, res, next) => {
  if (req.user.role !== "member") {
    return res.status(403).json({ message: "Member access is required." });
  }

  res.set("Cache-Control", "no-store");
  next();
});
const derivePasswordKey = promisify(scrypt);

memberPortalRouter.post("/change-password", async (req, res) => {
  const { currentPassword, newPassword } = req.body ?? {};

  if (
    typeof currentPassword !== "string" ||
    currentPassword.length === 0 ||
    currentPassword.length > 256 ||
    typeof newPassword !== "string" ||
    newPassword.length < 8 ||
    newPassword.length > 256
  ) {
    return res.status(400).json({
      message:
        "Enter your current password and a new password of 8–256 characters.",
    });
  }

  if (currentPassword === newPassword) {
    return res.status(400).json({
      message: "Choose a new password that differs from your current password.",
    });
  }

  const {
    rows: [account],
  } = await db.query(
    `SELECT password_hash FROM accounts WHERE id = $1 AND is_active = TRUE`,
    [req.user.id],
  );

  const [salt, savedKey] = account?.password_hash.split(":") ?? [];
  const savedKeyBuffer = Buffer.from(savedKey ?? "", "hex");

  if (!salt || savedKeyBuffer.length !== 64) {
    return res.status(401).json({ message: "Sign in again to continue." });
  }

  const currentKey = await derivePasswordKey(currentPassword, salt, 64);

  if (!timingSafeEqual(currentKey, savedKeyBuffer)) {
    return res
      .status(400)
      .json({ message: "Your current password is incorrect." });
  }

  const newSalt = randomBytes(16).toString("hex");
  const newKey = await derivePasswordKey(newPassword, newSalt, 64);

  const { rows } = await db.query(
    `WITH changed AS (
       UPDATE accounts
       SET password_hash = $1
       WHERE id = $2 AND password_hash = $3 AND is_active = TRUE
       RETURNING id
     ), revoked AS (
       DELETE FROM account_sessions
       WHERE account_id IN (SELECT id FROM changed)
     )
     SELECT id FROM changed`,
    [
      `${newSalt}:${newKey.toString("hex")}`,
      req.user.id,
      account.password_hash,
    ],
  );

  if (rows.length === 0) {
    return res.status(409).json({
      message: "Your account changed. Sign in again and retry.",
    });
  }

  return res.status(204).end();
});

memberPortalRouter.get("/membership", async (req, res) => {
  const {
    rows: [membership],
  } = await db.query(
    `WITH gym_date AS (
       SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date AS today
     )
     SELECT latest.plan_name AS "planName",
            latest.starts_on::text AS "startsOn",
            latest.expires_on::text AS "expiresOn",
            paid.paid_through::text AS "paidThrough",
            CASE
              WHEN paid.paid_through IS NULL THEN NULL
              ELSE GREATEST(paid.paid_through - d.today, 0)
            END AS "daysRemaining",
            CASE
              WHEN paid.paid_through IS NULL THEN 'no_package'
              WHEN paid.paid_through < d.today THEN 'expired'
              WHEN paid.paid_through <= d.today + 7 THEN 'expiring_soon'
              ELSE 'active'
            END AS status
     FROM gym_date AS d
     LEFT JOIN LATERAL (
       SELECT plan_name, starts_on, expires_on
       FROM memberships
       WHERE member_id = $1 AND starts_on <= d.today
       ORDER BY expires_on DESC, id
       LIMIT 1
     ) AS latest ON TRUE
     CROSS JOIN LATERAL (
       SELECT MAX(expires_on) AS paid_through
       FROM memberships
       WHERE member_id = $1
     ) AS paid`,
    [req.user.id],
  );

  res.json({ membership });
});

memberPortalRouter.get("/receipts", async (req, res) => {
  const { page = "1" } = req.query;

  if (typeof page !== "string" || !/^[1-9][0-9]{0,5}$/.test(page)) {
    return res.status(400).json({ message: "Enter a valid page number." });
  }

  const pageNumber = Number(page);
  const pageSize = 25;

  const { rows } = await db.query(
    `SELECT p.id AS "paymentId",
            m.plan_name AS "planName",
            m.starts_on::text AS "startsOn",
            m.expires_on::text AS "expiresOn",
            p.amount_minor AS "amountMinor",
            p.method,
            p.transfer_reference AS "transferReference",
            p.paid_at AS "paidAt"
     FROM payments AS p
     JOIN memberships AS m ON m.id = p.membership_id
     WHERE m.member_id = $1
     ORDER BY p.paid_at DESC, p.id DESC
     LIMIT $2 OFFSET $3`,
    [req.user.id, pageSize + 1, (pageNumber - 1) * pageSize],
  );

  res.json({
    currency: "ETB",
    receipts: rows.slice(0, pageSize),
    page: pageNumber,
    hasMore: rows.length > pageSize,
  });
});
const checkoutUuidPattern = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

const checkoutFields = `
  id,
  plan_id AS "planId",
  plan_name AS "planName",
  duration_days AS "durationDays",
  amount_minor AS "amountMinor",
  currency,
  status,
  created_at AS "createdAt"
`;
memberPortalRouter.use("/music", musicRouter);
memberPortalRouter.get("/plans", async (req, res) => {
  const { rows } = await db.query(`
    SELECT id, name,
           duration_days AS "durationDays",
           price_minor AS "priceMinor"
    FROM membership_plans
    WHERE is_active = TRUE
    ORDER BY duration_days, name
  `);

  res.json({ currency: "ETB", plans: rows });
});

memberPortalRouter.post("/checkout", async (req, res) => {
  const { planId, requestId } = req.body ?? {};

  if (
    typeof planId !== "string" ||
    !checkoutUuidPattern.test(planId) ||
    typeof requestId !== "string" ||
    !checkoutUuidPattern.test(requestId)
  ) {
    return res
      .status(400)
      .json({ message: "Enter a valid package ID and request ID." });
  }

  const memberId = req.user.id;

  const {
    rows: [created],
  } = await db.query(
    `INSERT INTO online_payment_attempts (
       member_id, plan_id, plan_name, duration_days,
       amount_minor, provider, status, client_request_id
     )
     SELECT $1, id, name, duration_days, price_minor, 'unassigned', 'created', $3
     FROM membership_plans
     WHERE id = $2 AND is_active = TRUE
     ON CONFLICT (member_id, client_request_id) DO NOTHING
     RETURNING ${checkoutFields}`,
    [memberId, planId, requestId],
  );

  if (created) {
    return res.status(201).json({ checkout: created });
  }

  const {
    rows: [existing],
  } = await db.query(
    `SELECT ${checkoutFields}
     FROM online_payment_attempts
     WHERE member_id = $1 AND client_request_id = $2`,
    [memberId, requestId],
  );

  if (!existing) {
    return res.status(404).json({ message: "Active package not found." });
  }

  if (existing.planId !== planId.toLowerCase()) {
    return res.status(409).json({
      message: "This request ID was already used for a different package.",
    });
  }

  res.json({ checkout: existing });
});
memberPortalRouter.get("/checkout/:id", async (req, res) => {
  const checkoutId = req.params.id;

  if (!checkoutUuidPattern.test(checkoutId)) {
    return res.status(400).json({ message: "Invalid checkout ID." });
  }

  const {
    rows: [checkout],
  } = await db.query(
    `SELECT ${checkoutFields}
     FROM online_payment_attempts
     WHERE id = $1 AND member_id = $2`,
    [checkoutId, req.user.id],
  );

  if (!checkout) {
    return res.status(404).json({ message: "Checkout not found." });
  }

  res.json({ checkout });
});

memberPortalRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  console.error("Member portal request failed:", error);
  res
    .status(500)
    .json({ message: "Could not load your membership information." });
});
