import { randomBytes, scrypt } from "node:crypto";
import { promisify } from "node:util";
import { db } from "../src/db.js";
console.log("Owner setup script started.");
const deriveKey = promisify(scrypt);

try {
  const name = process.env.OWNER_NAME?.trim();
  const phone = process.env.OWNER_PHONE?.trim();
  const password = process.env.OWNER_PASSWORD;

  if (!name || name.length < 2) {
    throw new Error("Enter an owner name correctly (at least 2 characters).");
  }

  if (!phone || !/^\+251[79][0-9]{8}$/.test(phone)) {
    throw new Error("Enter an Ethiopian mobile number in +251 format.");
  }

  if (!password || password.length < 8) {
    throw new Error("Enter an owner password of at least 8 characters.");
  }

  const salt = randomBytes(16).toString("hex");
  const key = await deriveKey(password, salt, 64);
  const passwordHash = `${salt}:${key.toString("hex")}`;

  const result = await db.query(
    `INSERT INTO accounts (full_name, phone, password_hash, role)
     SELECT $1, $2, $3, 'owner'
     WHERE NOT EXISTS (SELECT 1 FROM accounts WHERE role = 'owner')
     RETURNING full_name, role`,
    [name, phone, passwordHash],
  );

  if (result.rowCount === 0) {
    console.log("An owner account already exists.");
  } else {
    console.log(`Owner account created for ${result.rows[0].full_name}.`);
  }
} catch (error) {
  console.error("Owner setup failed:", error.message);
  process.exitCode = 1;
} finally {
  await db.end();
}
