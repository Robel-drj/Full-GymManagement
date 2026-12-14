import { Router } from "express";
import { db } from "../db.js";
import { requireAuth, requireOwner } from "../auth/auth.middleware.js";

export const ownerPlansRouter = Router();

ownerPlansRouter.use(requireAuth, requireOwner);

const planFields = `
  id,
  name,
  duration_days AS "durationDays",
  price_minor AS "priceMinor",
  is_active AS "isActive",
  description,
  benefits
`;
const allowedBenefits = new Set([
  "aerobics",
  "spa",
  "clothing_store",
  "trainer_support",
]);
function readPlan(body) {
  const name = typeof body?.name === "string" ? body.name.trim() : "";
  const durationDays = body?.durationDays;
  const priceMinor = body?.priceMinor;

  if (name.length < 2 || name.length > 120) return null;
  if (
    !Number.isInteger(durationDays) ||
    durationDays < 1 ||
    durationDays > 730
  ) {
    return null;
  }
  if (
    !Number.isInteger(priceMinor) ||
    priceMinor < 1 ||
    priceMinor > 2147483647
  ) {
    return null;
  }

 const description = body?.description;
 const benefits = body?.benefits;

 if (
   description !== undefined &&
   (typeof description !== "string" || description.length > 500)
 ) {
   return null;
 }

 if (
   benefits !== undefined &&
   (!Array.isArray(benefits) ||
     benefits.some((item) => !allowedBenefits.has(item)))
 ) {
   return null;
 }

 return {
   name,
   durationDays,
   priceMinor,
   description: description === undefined ? null : description.trim(),
   benefits: benefits === undefined ? null : [...new Set(benefits)],
 };
}

const invalidPlanMessage =
  "Enter a name of 2–120 characters, a duration of 1–730 days, and a valid positive price in cents.";

ownerPlansRouter.param("id", (req, res, next, id) => {
  const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

  if (!uuid.test(id)) {
    return res.status(400).json({ message: "Invalid package ID." });
  }

  next();
});

ownerPlansRouter.get("/", async (req, res) => {
  const { rows } = await db.query(`
    SELECT ${planFields}
    FROM membership_plans
    ORDER BY is_active DESC, duration_days, name
  `);

  res.json({ plans: rows });
});

ownerPlansRouter.post("/", async (req, res) => {
  const plan = readPlan(req.body);

  if (!plan) {
    return res.status(400).json({ message: invalidPlanMessage });
  }

 const {
   rows: [created],
 } = await db.query(
   `INSERT INTO membership_plans
     (name, duration_days, price_minor, description, benefits)
   VALUES ($1, $2, $3, COALESCE($4::text, ''), COALESCE($5::text[], ARRAY[]::text[]))
   RETURNING ${planFields}`,
   [
     plan.name,
     plan.durationDays,
     plan.priceMinor,
     plan.description,
     plan.benefits,
   ],
 );

  res.status(201).json({ plan: created });
});

ownerPlansRouter.put("/:id", async (req, res) => {
  const plan = readPlan(req.body);

  if (!plan) {
    return res.status(400).json({ message: invalidPlanMessage });
  }

 const {
   rows: [updated],
 } = await db.query(
   `UPDATE membership_plans
   SET name = $1,
       duration_days = $2,
       price_minor = $3,
       description = COALESCE($4::text, description),
       benefits = COALESCE($5::text[], benefits)
   WHERE id = $6
   RETURNING ${planFields}`,
   [
     plan.name,
     plan.durationDays,
     plan.priceMinor,
     plan.description,
     plan.benefits,
     req.params.id,
   ],
 );

  if (!updated) {
    return res.status(404).json({ message: "Package not found." });
  }

  res.json({ plan: updated });
});

ownerPlansRouter.patch("/:id/status", async (req, res) => {
  const { isActive } = req.body ?? {};

  if (typeof isActive !== "boolean") {
    return res.status(400).json({ message: "isActive must be true or false." });
  }

  const {
    rows: [updated],
  } = await db.query(
    `UPDATE membership_plans
     SET is_active = $1
     WHERE id = $2
     RETURNING ${planFields}`,
    [isActive, req.params.id],
  );

  if (!updated) {
    return res.status(404).json({ message: "Package not found." });
  }

  res.json({ plan: updated });
});

ownerPlansRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  if (error.code === "23505") {
    return res.status(409).json({
      message: "A package with this name already exists.",
    });
  }

  console.error("Package request failed:", error.code ?? error.name);
  res.status(500).json({ message: "Could not complete the package request." });
});
