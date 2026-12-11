import { randomBytes, scrypt } from "node:crypto";
import { promisify } from "node:util";
import { Router } from "express";
import { db } from "../db.js";
import { requireAuth, requireOwner } from "../auth/auth.middleware.js";

const deriveKey = promisify(scrypt);

export const ownerStaffRouter = Router();

ownerStaffRouter.use(requireAuth, requireOwner);

const staffFields = `
  id,
  full_name AS "fullName",
  phone,
  role,
  is_active AS "isActive"
`;

ownerStaffRouter.get("/", async (req, res) => {
  const { rows } = await db.query(`
    SELECT ${staffFields}
    FROM accounts
    WHERE role IN ('reception', 'trainer')
    ORDER BY full_name, id
  `);

  res.json({ staff: rows });
});

ownerStaffRouter.post("/", async (req, res) => {
  const { fullName, phone, password, role } = req.body ?? {};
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
    password.length < 12 ||
    password.length > 256
  ) {
    return res
      .status(400)
      .json({ message: "Enter a password of 12–256 characters." });
  }

  if (!["reception", "trainer"].includes(role)) {
    return res.status(400).json({ message: "Choose reception or trainer." });
  }

  const normalizedPhone = `+251${enteredPhone.slice(-9)}`;
  const salt = randomBytes(16).toString("hex");
  const key = await deriveKey(password, salt, 64);
  const passwordHash = `${salt}:${key.toString("hex")}`;

  const {
    rows: [staffMember],
  } = await db.query(
    `INSERT INTO accounts (full_name, phone, password_hash, role)
     VALUES ($1, $2, $3, $4)
     ON CONFLICT (phone) DO NOTHING
     RETURNING ${staffFields}`,
    [name, normalizedPhone, passwordHash, role],
  );

  if (!staffMember) {
    return res
      .status(409)
      .json({ message: "This phone number is already registered." });
  }

  res.status(201).json({ staffMember });
});

ownerStaffRouter.patch("/:id/status", async (req, res) => {
  const { id } = req.params;
  const { isActive } = req.body ?? {};
  const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

  if (!uuid.test(id) || typeof isActive !== "boolean") {
    return res.status(400).json({
      message: "Provide a valid staff ID and set isActive to true or false.",
    });
  }

  const {
    rows: [staffMember],
  } = await db.query(
    `WITH updated_staff AS (
       UPDATE accounts
       SET is_active = $2
       WHERE id = $1 AND role IN ('reception', 'trainer')
       RETURNING id, full_name, phone, role, is_active
     ), revoked_sessions AS (
       DELETE FROM account_sessions
       WHERE account_id IN (SELECT id FROM updated_staff WHERE is_active = FALSE)
     )
     SELECT ${staffFields}
     FROM updated_staff`,
    [id, isActive],
  );

  if (!staffMember) {
    return res.status(404).json({ message: "Staff account not found." });
  }

  res.json({ staffMember });
});

ownerStaffRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  console.error("Staff request failed:", error.code ?? error.name);
  res.status(500).json({ message: "Could not complete the staff request." });
});
