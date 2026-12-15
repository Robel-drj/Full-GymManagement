import express from "express";
import { db } from "./db.js";
import { authRouter } from "./auth/auth.routes.js";
import { ownerRouter } from "./owner/owner.routes.js";
import { ownerPlansRouter } from "./owner/plans.routes.js";
import { ownerStaffRouter } from "./owner/staff.routes.js";
import { membersRouter } from "./members/members.routes.js";
import { trainingRouter } from "./training/training.routes.js";
import { messagesRouter } from "./messages/messages.routes.js";
import { memberPortalRouter } from "./members/member-portal.routes.js";

const app = express();
const port = Number(process.env.PORT ?? 3001);
app.use("/api", (req, res, next) => {
  const origin = req.get("Origin");

  res.vary("Origin");

  if (origin === "http://localhost:53000") {
    res.set("Access-Control-Allow-Origin", origin);
    res.set("Access-Control-Allow-Methods", "GET, POST, PATCH, OPTIONS");
    res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");

    if (req.method === "OPTIONS") {
      return res.sendStatus(204);
    }
  }

  next();
});

app.use(express.json({ limit: "16kb" }));
app.use("/api/auth", authRouter);
app.get("/api/health", async (req, res) => {
  try {
    const { rows } = await db.query(`
      SELECT current_database() AS database,
             COUNT(*)::integer AS "planCount"
      FROM membership_plans
    `);

    res.json({ status: "ok", ...rows[0] });
  } catch (error) {
    console.error("Database check failed:", error.code, error.message);
    res.status(503).json({ status: "unavailable" });
  }
});
app.use("/api/member", memberPortalRouter); 
app.use("/api/messages", messagesRouter);
app.use("/api/training", trainingRouter);
app.use("/api/members", membersRouter);
app.use("/api/owner/staff", ownerStaffRouter);
app.use("/api/owner/plans", ownerPlansRouter);
app.use("/api/owner", ownerRouter);
app.listen(port, () => {
  console.log(`Gym API running at http://localhost:${port}`);
});
