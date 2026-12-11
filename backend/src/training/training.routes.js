import { Router } from "express";
import { db } from "../db.js";
import { requireAuth } from "../auth/auth.middleware.js";

export const trainingRouter = Router();

trainingRouter.use(requireAuth, (req, res, next) => {
  if (!["owner", "trainer", "member"].includes(req.user.role)) {
    return res.status(403).json({ message: "Training access is required." });
  }

  next();
});

function requirePublisher(req, res, next) {
  if (!["owner", "trainer"].includes(req.user.role)) {
    return res
      .status(403)
      .json({ message: "Owner or trainer access is required." });
  }

  next();
}

function readText(value) {
  return typeof value === "string" ? value.trim() : "";
}

function isHttpsUrl(value) {
  try {
    return new URL(value).protocol === "https:";
  } catch {
    return false;
  }
}

function parseEventTime(value) {
  const format =
    /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2})$/;

  if (typeof value !== "string" || !format.test(value)) return null;

  const calendarDate = value.slice(0, 10);
  const midnight = new Date(`${calendarDate}T00:00:00Z`);
  const timestamp = Date.parse(value);

  if (
    !Number.isFinite(timestamp) ||
    !Number.isFinite(midnight.getTime()) ||
    midnight.toISOString().slice(0, 10) !== calendarDate
  ) {
    return null;
  }

  return new Date(timestamp);
}

trainingRouter.get("/posts", async (req, res) => {
  const { rows } = await db.query(`
    SELECT p.id, p.title, p.body, p.video_url AS "videoUrl",
           p.created_at AS "createdAt", a.full_name AS "authorName"
    FROM trainer_posts AS p
    JOIN accounts AS a ON a.id = p.author_id
    ORDER BY p.created_at DESC, p.id DESC
    LIMIT 50
  `);

  res.json({ posts: rows });
});

trainingRouter.post("/posts", requirePublisher, async (req, res) => {
  const title = readText(req.body?.title);
  const body = readText(req.body?.body);
  const videoUrl = readText(req.body?.videoUrl);

  if (!title || title.length > 120 || !body || body.length > 4000) {
    return res.status(400).json({
      message:
        "Enter a title of up to 120 characters and a post of up to 4,000 characters.",
    });
  }

  if (videoUrl && (videoUrl.length > 2000 || !isHttpsUrl(videoUrl))) {
    return res.status(400).json({ message: "Enter a valid HTTPS video link." });
  }

  const {
    rows: [post],
  } = await db.query(
    `INSERT INTO trainer_posts (author_id, title, body, video_url)
     VALUES ($1, $2, $3, $4)
     RETURNING id, title, body, video_url AS "videoUrl", created_at AS "createdAt"`,
    [req.user.id, title, body, videoUrl || null],
  );

  res.status(201).json({ post: { ...post, authorName: req.user.fullName } });
});

trainingRouter.get("/events", async (req, res) => {
  const { rows } = await db.query(`
    SELECT e.id, e.title, e.description,
           e.starts_at AS "startsAt", e.ends_at AS "endsAt",
           a.full_name AS "createdByName"
    FROM gym_events AS e
    JOIN accounts AS a ON a.id = e.created_by
    WHERE e.ends_at > CURRENT_TIMESTAMP
    ORDER BY e.starts_at, e.id
    LIMIT 50
  `);

  res.json({ events: rows });
});

trainingRouter.post("/events", requirePublisher, async (req, res) => {
  const title = readText(req.body?.title);
  const description = readText(req.body?.description);
  const startsAt = parseEventTime(req.body?.startsAt);
  const endsAt = parseEventTime(req.body?.endsAt);

  if (!title || title.length > 120 || description.length > 4000) {
    return res.status(400).json({
      message:
        "Enter a title of up to 120 characters and a description of up to 4,000 characters.",
    });
  }

  if (!startsAt || !endsAt || endsAt <= startsAt) {
    return res.status(400).json({
      message:
        "Enter start and end times with a time zone. The end must be after the start.",
    });
  }

  const {
    rows: [event],
  } = await db.query(
    `INSERT INTO gym_events (created_by, title, description, starts_at, ends_at)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id, title, description, starts_at AS "startsAt", ends_at AS "endsAt"`,
    [req.user.id, title, description || null, startsAt, endsAt],
  );

  res
    .status(201)
    .json({ event: { ...event, createdByName: req.user.fullName } });
});

trainingRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  console.error("Training request failed:", error);
  res.status(500).json({ message: "Could not complete the training request." });
});
