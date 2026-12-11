import { Router } from "express";
import { db } from "../db.js";
import { requireAuth } from "../auth/auth.middleware.js";

export const messagesRouter = Router();

messagesRouter.use(requireAuth);

const uuidPattern = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

function requireSender(req, res, next) {
  if (!["owner", "trainer"].includes(req.user.role)) {
    return res
      .status(403)
      .json({ message: "Owner or trainer access is required." });
  }

  next();
}

function requireMember(req, res, next) {
  if (req.user.role !== "member") {
    return res.status(403).json({ message: "Member access is required." });
  }

  next();
}

messagesRouter.get("/recipients", requireSender, async (req, res) => {
  const { search = "" } = req.query;

  if (typeof search !== "string" || search.length > 120) {
    return res.status(400).json({ message: "Enter a valid name to search." });
  }

  const { rows } = await db.query(
    `SELECT id, full_name AS "fullName"
     FROM accounts
     WHERE role = 'member'
       AND is_active = TRUE
       AND ($1 = '' OR strpos(lower(full_name), lower($1)) > 0)
     ORDER BY full_name, id
     LIMIT 25`,
    [search.trim()],
  );

  res.json({ members: rows });
});

messagesRouter.post("/", requireSender, async (req, res) => {
  const { memberId, subject, body } = req.body ?? {};
  const cleanSubject = typeof subject === "string" ? subject.trim() : "";
  const cleanBody = typeof body === "string" ? body.trim() : "";

  if (typeof memberId !== "string" || !uuidPattern.test(memberId)) {
    return res.status(400).json({ message: "Choose a valid member." });
  }

  if (
    !cleanSubject ||
    cleanSubject.length > 120 ||
    !cleanBody ||
    cleanBody.length > 4000
  ) {
    return res.status(400).json({
      message:
        "Enter a subject of up to 120 characters and a message of up to 4,000 characters.",
    });
  }

  const {
    rows: [message],
  } = await db.query(
    `INSERT INTO member_messages (sender_id, member_id, subject, body)
     SELECT $1, id, $3, $4
     FROM accounts
     WHERE id = $2 AND role = 'member' AND is_active = TRUE
     RETURNING id, member_id AS "memberId", subject, body, sent_at AS "sentAt"`,
    [req.user.id, memberId, cleanSubject, cleanBody],
  );

  if (!message) {
    return res.status(404).json({ message: "Active member not found." });
  }

  res.status(201).json({ message });
});

messagesRouter.get("/inbox", requireMember, async (req, res) => {
  const { page = "1" } = req.query;

  if (typeof page !== "string" || !/^[1-9][0-9]{0,5}$/.test(page)) {
    return res.status(400).json({ message: "Enter a valid page number." });
  }

  const pageNumber = Number(page);
  const pageSize = 25;

  const {
    rows: [inbox],
  } = await db.query(
    `WITH inbox_page AS (
       SELECT m.id, m.subject, m.body, m.sent_at AS "sentAt",
              m.read_at AS "readAt", a.full_name AS "senderName"
       FROM member_messages AS m
       JOIN accounts AS a ON a.id = m.sender_id
       WHERE m.member_id = $1
       ORDER BY m.sent_at DESC, m.id DESC
       LIMIT $2 OFFSET $3
     )
     SELECT
       (SELECT COUNT(*)::integer FROM member_messages
        WHERE member_id = $1 AND read_at IS NULL) AS "unreadCount",
       (SELECT COALESCE(
          json_agg(inbox_page ORDER BY "sentAt" DESC, id DESC), '[]'::json
        ) FROM inbox_page) AS messages`,
    [req.user.id, pageSize + 1, (pageNumber - 1) * pageSize],
  );

  res.set("Cache-Control", "no-store").json({
    unreadCount: inbox.unreadCount,
    messages: inbox.messages.slice(0, pageSize),
    page: pageNumber,
    hasMore: inbox.messages.length > pageSize,
  });
});

messagesRouter.patch("/:id/read", requireMember, async (req, res) => {
  if (!uuidPattern.test(req.params.id)) {
    return res.status(400).json({ message: "Invalid message ID." });
  }

  const {
    rows: [message],
  } = await db.query(
    `UPDATE member_messages
     SET read_at = COALESCE(read_at, CURRENT_TIMESTAMP)
     WHERE id = $1 AND member_id = $2
     RETURNING id, read_at AS "readAt"`,
    [req.params.id, req.user.id],
  );

  if (!message) {
    return res.status(404).json({ message: "Message not found." });
  }

  res.json({ message });
});

messagesRouter.use((error, req, res, next) => {
  if (res.headersSent) return next(error);

  console.error("Message request failed:", error);
  res.status(500).json({ message: "Could not complete the message request." });
});
