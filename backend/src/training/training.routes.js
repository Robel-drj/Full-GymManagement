import { Router } from "express";
import { db } from "../db.js";
import { requireAuth } from "../auth/auth.middleware.js";
import {
  receiveTrainingMedia,
  uploadTrainingMedia,
  removeTrainingMedia,
} from "./training-media.js";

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
function trainingPlaybackUrl(videoUrl) {
  if (!videoUrl) return null;

  let url;
  try {
    url = new URL(videoUrl);
  } catch {
    return null;
  }

  const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
  const prefix = `/${cloudName}/video/upload/`;

  if (
    !cloudName ||
    url.protocol !== "https:" ||
    url.hostname !== "res.cloudinary.com" ||
    !url.pathname.startsWith(prefix) ||
    !/\.(mp4|mov)$/i.test(url.pathname)
  ) {
    return null;
  }

  url.pathname =
    `${prefix}vc_h264,ac_aac/` +
    url.pathname.slice(prefix.length).replace(/\.(mp4|mov)$/i, ".mp4");

  return url.toString();
}

trainingRouter.get("/posts", async (req, res) => {
  const { rows } = await db.query(`
    SELECT p.id, p.title, p.body, p.video_url AS "videoUrl",p.image_url AS "imageUrl",
           p.created_at AS "createdAt", a.full_name AS "authorName"
    FROM trainer_posts AS p
    JOIN accounts AS a ON a.id = p.author_id
    ORDER BY p.created_at DESC, p.id DESC
    LIMIT 50
  `);

 res.json({
   posts: rows.map((post) => ({
     ...post,
     videoPlaybackUrl: trainingPlaybackUrl(post.videoUrl),
   })),
 });
});

trainingRouter.post(
  "/posts",
  requirePublisher,
  receiveTrainingMedia,
  async (req, res) => {
    const title = readText(req.body?.title);
    const body = readText(req.body?.body);
    const videoLink = readText(req.body?.videoUrl);

    if (!title || title.length > 120 || !body || body.length > 4000) {
      return res.status(400).json({
        message:
          "Enter a title of up to 120 characters and a post of up to 4,000 characters.",
      });
    }

    if (videoLink && (videoLink.length > 2000 || !isHttpsUrl(videoLink))) {
      return res
        .status(400)
        .json({ message: "Enter a valid HTTPS video link." });
    }

    if (req.file && videoLink) {
      return res.status(400).json({
        message: "Choose either a file or a video link.",
      });
    }

    const asset = req.file ? await uploadTrainingMedia(req.file) : null;
    const imageUrl = asset?.resourceType === "image" ? asset.url : null;
    const videoUrl =
      asset?.resourceType === "video" ? asset.url : videoLink || null;
    let post;

    try {
      const { rows } = await db.query(
        `INSERT INTO trainer_posts (author_id, title, body, video_url, image_url)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, title, body,
                 video_url AS "videoUrl",
                 image_url AS "imageUrl",
                 created_at AS "createdAt"`,
        [req.user.id, title, body, videoUrl, imageUrl],
      );

      post = rows[0];
    } catch (error) {
      if (asset) {
        await removeTrainingMedia(asset).catch(() => {
          console.error(
            "Could not remove unused training media:",
            asset.publicId,
          );
        });
      }
      throw error;
    }

   res.status(201).json({
     post: {
       ...post,
       authorName: req.user.fullName,
       videoPlaybackUrl: trainingPlaybackUrl(post.videoUrl),
     },
   });
  },
);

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
trainingRouter.get("/schedule", async (req, res) => {
  const { id, role } = req.user;

  if (role !== "trainer" && role !== "member") {
    return res
      .status(403)
      .json({ message: "Trainer or member access is required." });
  }

  const { rows: schedule } = await db.query(
    `WITH gym_date AS (
       SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date AS today
     )
     SELECT s.id, s.weekday,
            LEFT(s.starts_at::text, 5) AS "startsAt",
            LEFT(s.ends_at::text, 5) AS "endsAt",
            s.description,
            trainer.full_name AS "trainerName"
     FROM trainer_weekly_schedules AS s
     JOIN accounts AS trainer ON trainer.id = s.trainer_id
     CROSS JOIN gym_date AS d
     WHERE trainer.role = 'trainer'
       AND trainer.is_active = TRUE
       AND (
         ($2::text = 'trainer' AND s.trainer_id = $1)
         OR (
           $2::text = 'member' AND EXISTS (
             SELECT 1
             FROM memberships AS m
             WHERE m.member_id = $1
               AND m.trainer_id = s.trainer_id
               AND d.today BETWEEN m.starts_on AND m.expires_on
           )
         )
       )
     ORDER BY s.weekday, s.starts_at, s.id`,
    [id, role],
  );

  res.set("Cache-Control", "no-store").json({ schedule });
});

trainingRouter.post("/schedule", async (req, res) => {
  if (req.user.role !== "trainer") {
    return res
      .status(403)
      .json({ message: "Only a trainer can create a schedule." });
  }

  const { weekday, startsAt, endsAt, description } = req.body ?? {};
  const details = typeof description === "string" ? description.trim() : "";
  const timePattern = /^(?:[01]\d|2[0-3]):[0-5]\d$/;

  if (
    !Number.isInteger(weekday) ||
    weekday < 1 ||
    weekday > 7 ||
    typeof startsAt !== "string" ||
    !timePattern.test(startsAt) ||
    typeof endsAt !== "string" ||
    !timePattern.test(endsAt) ||
    endsAt <= startsAt ||
    !details ||
    details.length > 500
  ) {
    return res.status(400).json({
      message: "Choose a day, an end time after the start, and a description.",
    });
  }

  const {
    rows: [slot],
  } = await db.query(
    `INSERT INTO trainer_weekly_schedules
       (trainer_id, weekday, starts_at, ends_at, description)
     VALUES ($1, $2, $3, $4, $5)
     ON CONFLICT (trainer_id, weekday, starts_at, ends_at) DO NOTHING
     RETURNING id`,
    [req.user.id, weekday, startsAt, endsAt, details],
  );

  if (!slot) {
    return res
      .status(409)
      .json({ message: "You already have this schedule entry." });
  }

  res.status(201).json({ id: slot.id });
});
trainingRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  console.error("Training request failed:", error);
  res.status(500).json({ message: "Could not complete the training request." });
});
