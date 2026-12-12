import { createHash, randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";
import { Router } from "express";
import { db } from "../db.js";
import { requireAuth } from "./auth.middleware.js";
import { registerMember } from "../members/members.routes.js";
const deriveKey = promisify(scrypt);

export const authRouter = Router();
authRouter.post("/register", registerMember);
authRouter.post("/login", async (req, res) => {
  const { phone, password } = req.body ?? {};
  const enteredPhone = typeof phone === "string" ? phone.trim() : "";

  if (
    !/^(?:\+251|251|0)[79][0-9]{8}$/.test(enteredPhone) ||
    typeof password !== "string" ||
    password.length === 0 ||
    password.length > 256
  ) {
    return res.status(400).json({
      message: "Enter a valid Ethiopian mobile number and password.",
    });
  }

  const normalizedPhone = `+251${enteredPhone.slice(-9)}`;

  try {
    const {
      rows: [account],
    } = await db.query(
      `SELECT id, full_name, phone, password_hash, role, is_active
       FROM accounts
       WHERE phone = $1`,
      [normalizedPhone],
    );

    const [salt, savedKey] = account
      ? account.password_hash.split(":")
      : ["0".repeat(32), "0".repeat(128)];

    const enteredKey = await deriveKey(password, salt, 64);
    const passwordMatches = timingSafeEqual(
      enteredKey,
      Buffer.from(savedKey, "hex"),
    );

    if (!account?.is_active || !passwordMatches) {
      return res.status(401).json({ message: "Invalid phone or password." });
    }

    const token = randomBytes(32).toString("hex");
    const tokenHash = createHash("sha256").update(token).digest("hex");

    const {
      rows: [session],
    } = await db.query(
      `INSERT INTO account_sessions (token_hash, account_id, expires_at)
       VALUES ($1, $2, CURRENT_TIMESTAMP + INTERVAL '12 hours')
       RETURNING expires_at AS "expiresAt"`,
      [tokenHash, account.id],
    );

    return res.set("Cache-Control", "no-store").json({
      token,
      expiresAt: session.expiresAt,
      user: {
        id: account.id,
        fullName: account.full_name,
        phone: account.phone,
        role: account.role,
      },
    });
  } catch (error) {
    console.error("Login failed:", error.code ?? error.name);
    return res.status(500).json({ message: "Could not sign in." });
  }
});
authRouter.get("/me", requireAuth, (req, res) => {
  res.set("Cache-Control", "no-store").json({ user: req.user });
});
