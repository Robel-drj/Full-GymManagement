import { randomBytes, scrypt } from "node:crypto";
import { promisify } from "node:util";
import { Router } from "express";
import { db } from "../db.js";
import { requireAuth, requireOwner } from "../auth/auth.middleware.js";
function isUuid(value) {
  return (
    typeof value === "string" &&
    /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(value)
  );
}
const deriveKey = promisify(scrypt);

export const membersRouter = Router();
membersRouter.use(requireAuth, (req, res, next) => {
  if (!["owner", "reception"].includes(req.user.role)) {
    return res.status(403).json({
      message: "Owner or reception access is required.",
    });
  }

  next();
});
membersRouter.get("/available-plans", async (req, res) => {
 const { rows } = await db.query(`
  SELECT id,
         name,
         duration_days AS "durationDays",
         price_minor AS "priceMinor",
         description,
         benefits
  FROM membership_plans
  WHERE is_active = TRUE
  ORDER BY duration_days, name
`);

  res.json({ plans: rows });
});
 membersRouter.post("/:id/memberships", async (req, res) => {
   const { planId, requestId, method, transferReference } = req.body ?? {};

   if (!isUuid(req.params.id) || !isUuid(planId) || !isUuid(requestId)) {
     return res.status(400).json({
       message: "Enter a valid member ID, package ID, and request ID.",
     });
   }

   if (!["cash", "bank_transfer"].includes(method)) {
     return res.status(400).json({
       message: "Choose cash or bank_transfer.",
     });
   }

   const reference =
     method === "bank_transfer" && typeof transferReference === "string"
       ? transferReference.trim()
       : null;

   if (method === "bank_transfer" && (!reference || reference.length > 100)) {
     return res.status(400).json({
       message: "Enter a bank transfer reference of up to 100 characters.",
     });
   }

   const memberId = req.params.id.toLowerCase();
   const packageId = planId.toLowerCase();
   const client = await db.connect();

   try {
     await client.query("BEGIN");

     // Lock this member so two renewals calculate their dates one at a time.
     const {
       rows: [member],
     } = await client.query(
       `SELECT id, is_active
       FROM accounts
       WHERE id = $1 AND role = 'member'
       FOR UPDATE`,
       [memberId],
     );

     if (!member) {
       await client.query("ROLLBACK");
       return res.status(404).json({ message: "Member not found." });
     }

     const {
       rows: [previous],
     } = await client.query(
       `SELECT p.id AS "paymentId",
              p.recorded_by AS "recordedBy",
              p.amount_minor AS "amountMinor",
              p.method,
              p.transfer_reference AS "transferReference",
              p.paid_at AS "paidAt",
              m.id AS "membershipId",
              m.member_id AS "memberId",
              m.plan_id AS "planId",
              m.plan_name AS "planName",
              m.starts_on::text AS "startsOn",
              m.expires_on::text AS "expiresOn"
       FROM payments AS p
       JOIN memberships AS m ON m.id = p.membership_id
       WHERE p.staff_request_id = $1`,
       [requestId],
     );

     if (previous) {
       await client.query("ROLLBACK");

       if (
         previous.memberId !== memberId ||
         previous.planId !== packageId ||
         previous.recordedBy !== req.user.id ||
         previous.method !== method ||
         previous.transferReference !== reference
       ) {
         return res.status(409).json({
           message: "This request ID was already used for a different payment.",
         });
       }

       const { recordedBy, ...receipt } = previous;
       return res.json({ receipt });
     }

     if (!member.is_active) {
       await client.query("ROLLBACK");
       return res
         .status(409)
         .json({ message: "This member account is inactive." });
     }

     const {
       rows: [plan],
     } = await client.query(
       `SELECT id, name, duration_days, price_minor
       FROM membership_plans
       WHERE id = $1 AND is_active = TRUE
       FOR SHARE`,
       [packageId],
     );

     if (!plan) {
       await client.query("ROLLBACK");
       return res.status(404).json({ message: "Active package not found." });
     }

     const {
       rows: [membership],
     } = await client.query(
       `INSERT INTO memberships (member_id, plan_id, plan_name, starts_on, expires_on)
       SELECT $1, $2, $3, start_date, start_date + ($4::integer - 1)
       FROM (
         SELECT GREATEST(
           (clock_timestamp() AT TIME ZONE 'Africa/Addis_Ababa')::date,
           MAX(expires_on) + 1
         ) AS start_date
         FROM memberships
         WHERE member_id = $1
       ) AS dates
       RETURNING id AS "membershipId",
                 member_id AS "memberId",
                 plan_id AS "planId",
                 plan_name AS "planName",
                 starts_on::text AS "startsOn",
                 expires_on::text AS "expiresOn"`,
       [memberId, plan.id, plan.name, plan.duration_days],
     );

     const {
       rows: [payment],
     } = await client.query(
       `INSERT INTO payments (
         membership_id, amount_minor, method, recorded_by,
         transfer_reference, staff_request_id
       )
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id AS "paymentId",
                 amount_minor AS "amountMinor",
                 method,
                 transfer_reference AS "transferReference",
                 paid_at AS "paidAt"`,
       [
         membership.membershipId,
         plan.price_minor,
         method,
         req.user.id,
         reference,
         requestId,
       ],
     );

     await client.query("COMMIT");
     return res.status(201).json({ receipt: { ...membership, ...payment } });
   } catch (error) {
     await client.query("ROLLBACK");

     if (
       error.code === "23505" &&
       error.constraint === "payments_staff_request_id_key"
     ) {
       return res
         .status(409)
         .json({ message: "This request ID was already used." });
     }

     throw error;
   } finally {
     client.release();
   }
 });

  const memberFields = `
  id,
  full_name AS "fullName",
  phone,
  role,
  is_active AS "isActive",
  created_at AS "createdAt"
 `;
 membersRouter.get("/:id/memberships", async (req, res) => {
  const memberId = req.params.id;
  const { page = "1" } = req.query;

  if (!isUuid(memberId)) {
    return res.status(400).json({ message: "Invalid member ID." });
  }

  if (typeof page !== "string" || !/^[1-9][0-9]{0,5}$/.test(page)) {
    return res.status(400).json({ message: "Enter a valid page number." });
  }

  const {
    rows: [member],
  } = await db.query(
    `SELECT ${memberFields}
     FROM accounts
     WHERE id = $1 AND role = 'member'`,
    [memberId],
  );

  if (!member) {
    return res.status(404).json({ message: "Member not found." });
  }

  const pageNumber = Number(page);
  const pageSize = 25;

  const { rows } = await db.query(
    `SELECT m.id AS "membershipId",
    m.trainer_id AS "trainerId",
trainer.full_name AS "trainerName",
(
  m.expires_on >= (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date
  AND (
    'trainer_support' = ANY(plan.benefits)
    OR m.trainer_id IS NOT NULL
  )
) AS "showTrainerOptions",
            m.plan_id AS "planId",
            m.plan_name AS "planName",
            m.starts_on::text AS "startsOn",
            m.expires_on::text AS "expiresOn",
            p.id AS "paymentId",
            p.amount_minor AS "amountMinor",
            p.method,
            p.transfer_reference AS "transferReference",
            p.paid_at AS "paidAt",
            staff.full_name AS "recordedByName"
            
     FROM memberships AS m
     JOIN membership_plans AS plan ON plan.id = m.plan_id
LEFT JOIN accounts AS trainer ON trainer.id = m.trainer_id
     JOIN payments AS p ON p.membership_id = m.id
     LEFT JOIN accounts AS staff ON staff.id = p.recorded_by
     WHERE m.member_id = $1
     ORDER BY p.paid_at DESC, p.id DESC
     LIMIT $2 OFFSET $3`,
    [memberId, pageSize + 1, (pageNumber - 1) * pageSize],
  );

  res.json({
    member,
    currency: "ETB",
    receipts: rows.slice(0, pageSize),
    page: pageNumber,
    hasMore: rows.length > pageSize,
  });
  });
 membersRouter.get("/", async (req, res) => {
  const { search = "", page = "1", status = "all" } = req.query;

  if (typeof search !== "string" || search.length > 120) {
    return res.status(400).json({ message: "Enter a valid search term." });
  }

  if (typeof page !== "string" || !/^[1-9][0-9]{0,5}$/.test(page)) {
    return res.status(400).json({ message: "Enter a valid page number." });
  }

  const statuses = [
    "all",
    "active",
    "expiring_soon",
    "expired",
    "no_package",
    "inactive",
  ];

  if (!statuses.includes(status)) {
    return res
      .status(400)
      .json({ message: "Choose a valid membership status." });
  }

  const term = search.trim();
  const phoneTerm = /^0[79][0-9]*$/.test(term) ? `+251${term.slice(1)}` : term;
  const pageNumber = Number(page);
  const pageSize = 25;
  const offset = (pageNumber - 1) * pageSize;

  const { rows } = await db.query(
    `WITH gym_date AS (
       SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date AS today
     ), member_roster AS (
       SELECT a.id, a.full_name, a.phone, a.role, a.is_active, a.created_at,
              package.plan_name, package.starts_on, package.expires_on,
              paid.paid_through,
              CASE
                WHEN paid.paid_through IS NULL THEN NULL
                ELSE GREATEST(paid.paid_through - d.today, 0)
              END AS days_remaining,
              CASE
                WHEN NOT a.is_active THEN 'inactive'
                WHEN paid.paid_through IS NULL THEN 'no_package'
                WHEN paid.paid_through < d.today THEN 'expired'
                WHEN paid.paid_through <= d.today + 7 THEN 'expiring_soon'
                ELSE 'active'
              END AS membership_status
       FROM accounts AS a
       CROSS JOIN gym_date AS d
       LEFT JOIN LATERAL (
         SELECT m.plan_name, m.starts_on, m.expires_on
         FROM memberships AS m
         WHERE m.member_id = a.id AND m.starts_on <= d.today
         ORDER BY m.expires_on DESC, m.id
         LIMIT 1
       ) AS package ON TRUE
       LEFT JOIN LATERAL (
         SELECT MAX(m.expires_on) AS paid_through
         FROM memberships AS m
         WHERE m.member_id = a.id
       ) AS paid ON TRUE
       WHERE a.role = 'member'
         AND (
           $1 = ''
           OR strpos(lower(a.full_name), lower($1)) > 0
           OR strpos(a.phone, $2) > 0
         )
     )
     SELECT ${memberFields},
            plan_name AS "planName",
            starts_on::text AS "startsOn",
            expires_on::text AS "expiresOn",
            paid_through::text AS "paidThrough",
            days_remaining AS "daysRemaining",
            membership_status AS "status"
     FROM member_roster
     WHERE $3 = 'all' OR membership_status = $3
     ORDER BY full_name, id
     LIMIT $4 OFFSET $5`,
    [term, phoneTerm, status, pageSize + 1, offset],
  );

  res.json({
    members: rows.slice(0, pageSize),
    page: pageNumber,
    hasMore: rows.length > pageSize,
  });
 });

export async function registerMember(req, res) {
  const { fullName, phone, password } = req.body ?? {};
  const name = typeof fullName === "string" ? fullName.trim() : "";
  const enteredPhone = typeof phone === "string" ? phone.trim() : "";

  if (name.length < 2 || name.length > 120) {
    return res
      .status(400)
      .json({ message: "Enter a name of 2–120 characters." });
  }

  if (!/^(?:\+251|251|0)[79][0-9]{8}$/.test(enteredPhone)) {
    return res
      .status(400)
      .json({ message: "Enter a valid Ethiopian mobile number." });
  }

  if (
    typeof password !== "string" ||
    password.length < 8 ||
    password.length > 256
  ) {
    return res
      .status(400)
      .json({ message: "Enter a password of 8–256 characters." });
  }

  const normalizedPhone = `+251${enteredPhone.slice(-9)}`;
  const salt = randomBytes(16).toString("hex");
  const key = await deriveKey(password, salt, 64);
  const passwordHash = `${salt}:${key.toString("hex")}`;

  const {
    rows: [member],
  } = await db.query(
    `INSERT INTO accounts (full_name, phone, password_hash, role)
     VALUES ($1, $2, $3, 'member')
     ON CONFLICT (phone) DO NOTHING
     RETURNING ${memberFields}`,
    [name, normalizedPhone, passwordHash],
  );

  if (!member) {
    return res
      .status(409)
      .json({ message: "This phone number is already registered." });
  }

  res.status(201).json({ member });
}

membersRouter.post("/", registerMember);
membersRouter.post("/:id/renewal-reminder", async (req, res) => {
  const memberId = req.params.id;

  if (!isUuid(memberId)) {
    return res.status(400).json({ message: "Invalid member ID." });
  }

  const {
    rows: [result],
  } = await db.query(
    `WITH gym_date AS (
       SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date AS today
     ), eligible AS (
       SELECT a.id, MAX(m.expires_on) AS due_on
       FROM accounts AS a
       JOIN memberships AS m ON m.member_id = a.id
       CROSS JOIN gym_date AS d
       WHERE a.id = $1 AND a.role = 'member' AND a.is_active = TRUE
       GROUP BY a.id, d.today
       HAVING MAX(m.expires_on) BETWEEN d.today AND d.today + 7
     ), sent AS (
       INSERT INTO member_messages (sender_id, member_id, subject, body, renewal_due_on)
       SELECT $2, id, 'Membership renewal reminder',
              'Your gym membership is paid through ' || due_on::text ||
              '. Contact reception to renew your package.',
              due_on
       FROM eligible
       ON CONFLICT (member_id, renewal_due_on) DO NOTHING
       RETURNING id
     )
     SELECT EXISTS (SELECT 1 FROM eligible) AS eligible,
            EXISTS (SELECT 1 FROM sent) AS sent`,
    [memberId, req.user.id],
  );

  if (!result.eligible) {
    return res.status(409).json({
      message: "This member is no longer due to renew within seven days.",
    });
  }

  return res.status(result.sent ? 201 : 200).json({
    message: result.sent
      ? "Renewal reminder sent."
      : "A reminder was already sent for this expiry date.",
  });
});
membersRouter.get("/reception-summary", async (req, res) => {
  const {
    rows: [summary],
  } = await db.query(`
    WITH gym_date AS (
      SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date AS today
    ), member_status AS (
      SELECT a.id, MAX(m.expires_on) AS paid_through
      FROM accounts AS a
      LEFT JOIN memberships AS m ON m.member_id = a.id
      WHERE a.role = 'member' AND a.is_active = TRUE
      GROUP BY a.id
    )
    SELECT
      (COUNT(*) FILTER (
        WHERE paid_through BETWEEN d.today AND d.today + 7
      ))::integer AS "expiringSoon",
      (COUNT(*) FILTER (
        WHERE paid_through < d.today
      ))::integer AS "expired",
      (COUNT(*) FILTER (
        WHERE paid_through IS NULL
      ))::integer AS "noPackage"
    FROM member_status
    CROSS JOIN gym_date AS d
  `);

  res.set("Cache-Control", "no-store").json(summary);
});
membersRouter.patch("/:id", async (req, res) => {
  if (req.user.role !== "owner") {
    return res.status(403).json({ message: "Owner access is required." });
  }

  const memberId = req.params.id;
  const { fullName, phone } = req.body ?? {};
  const name = typeof fullName === "string" ? fullName.trim() : "";
  const enteredPhone = typeof phone === "string" ? phone.trim() : "";

  if (!isUuid(memberId)) {
    return res.status(400).json({ message: "Invalid member ID." });
  }

  if (name.length < 2 || name.length > 120) {
    return res
      .status(400)
      .json({ message: "Enter a name of 2–120 characters." });
  }

  if (!/^(?:\+251|251|0)[79][0-9]{8}$/.test(enteredPhone)) {
    return res
      .status(400)
      .json({ message: "Enter a valid Ethiopian mobile number." });
  }

  try {
    const {
      rows: [member],
    } = await db.query(
      `UPDATE accounts
       SET full_name = $2, phone = $3
       WHERE id = $1 AND role = 'member'
       RETURNING ${memberFields}`,
      [memberId, name, `+251${enteredPhone.slice(-9)}`],
    );

    if (!member) {
      return res.status(404).json({ message: "Member not found." });
    }

    return res.json({ member });
  } catch (error) {
    if (error.code === "23505") {
      return res
        .status(409)
        .json({ message: "This phone number is already registered." });
    }

    throw error;
  }
});
membersRouter.patch("/:id/status", async (req, res) => {
  if (req.user.role !== "owner") {
    return res.status(403).json({ message: "Owner access is required." });
  }

  const { id } = req.params;
  const { isActive } = req.body ?? {};

  if (!isUuid(id) || typeof isActive !== "boolean") {
    return res.status(400).json({
      message: "Provide a valid member ID and set isActive to true or false.",
    });
  }

  const {
    rows: [member],
  } = await db.query(
    `WITH updated_member AS (
       UPDATE accounts
       SET is_active = $2
       WHERE id = $1 AND role = 'member'
       RETURNING id, full_name, phone, role, is_active, created_at
     ), revoked_sessions AS (
       DELETE FROM account_sessions
       WHERE account_id IN (
         SELECT id FROM updated_member WHERE is_active = FALSE
       )
     )
     SELECT ${memberFields}
     FROM updated_member`,
    [id, isActive],
  );

  if (!member) {
    return res.status(404).json({ message: "Member not found." });
  }

  return res.json({ member });
});
membersRouter.get("/trainer-options", async (req, res) => {
  const { rows: trainers } = await db.query(`
    SELECT id, full_name AS "fullName"
    FROM accounts
    WHERE role = 'trainer' AND is_active = TRUE
    ORDER BY full_name, id
  `);

  res.json({ trainers });
});

membersRouter.patch(
  "/:id/memberships/:membershipId/trainer",
  async (req, res) => {
    const { id, membershipId } = req.params;
    const { trainerId } = req.body ?? {};

    if (
      !isUuid(id) ||
      !isUuid(membershipId) ||
      (trainerId !== null && !isUuid(trainerId))
    ) {
      return res.status(400).json({
        message:
          "Provide valid member and membership IDs, and a trainer ID or null.",
      });
    }

    const {
      rows: [assignment],
    } = await db.query(
      `WITH updated AS (
       UPDATE memberships AS m
       SET trainer_id = $3::uuid
       FROM membership_plans AS p, accounts AS member
       WHERE m.id = $2
         AND m.member_id = $1
         AND p.id = m.plan_id
         AND member.id = m.member_id
         AND member.role = 'member'
         AND member.is_active = TRUE
         AND m.expires_on >=
             (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date
         AND (
           $3::uuid IS NULL
           OR (
             'trainer_support' = ANY(p.benefits)
             AND EXISTS (
               SELECT 1
               FROM accounts AS trainer
               WHERE trainer.id = $3::uuid
                 AND trainer.role = 'trainer'
                 AND trainer.is_active = TRUE
             )
           )
         )
       RETURNING m.trainer_id
     )
     SELECT u.trainer_id AS "trainerId", a.full_name AS "trainerName"
     FROM updated AS u
     LEFT JOIN accounts AS a ON a.id = u.trainer_id`,
      [id, membershipId, trainerId],
    );

    if (!assignment) {
      return res.status(409).json({
        message:
          "This assignment is unavailable. Check the package, membership dates, and trainer status.",
      });
    }

    res.json({ assignment });
  },
);
membersRouter.patch("/:id/password", requireOwner, async (req, res) => {
  const { id } = req.params;
  const { newPassword } = req.body ?? {};

  if (!isUuid(id)) {
    return res.status(400).json({ message: "Invalid member ID." });
  }

  if (
    typeof newPassword !== "string" ||
    newPassword.length < 8 ||
    newPassword.length > 256
  ) {
    return res.status(400).json({
      message: "Enter a password of 8–256 characters.",
    });
  }

  const salt = randomBytes(16).toString("hex");
  const key = await deriveKey(newPassword, salt, 64);
  const passwordHash = `${salt}:${key.toString("hex")}`;

  const { rowCount } = await db.query(
    `WITH changed AS (
       UPDATE accounts
       SET password_hash = $1
       WHERE id = $2 AND role = 'member'
       RETURNING id
     ), revoked AS (
       DELETE FROM account_sessions
       WHERE account_id IN (SELECT id FROM changed)
     )
     SELECT id FROM changed`,
    [passwordHash, id],
  );

  if (rowCount === 0) {
    return res.status(404).json({ message: "Member not found." });
  }

  return res.status(204).end();
});
membersRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  console.error("Member request failed:", error);
  res.status(500).json({ message: "Could not complete the member request." });
});
