import { Router } from "express";
import { db } from "../db.js";
import { requireAuth, requireOwner } from "../auth/auth.middleware.js";

export const ownerRouter = Router();

ownerRouter.get("/dashboard", requireAuth, requireOwner, async (req, res) => {
  const {
    rows: [summary],
  } = await db.query(`
    WITH gym_date AS (
      SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Africa/Addis_Ababa')::date AS today
    ), days AS (
      SELECT d.today - n.days_ago AS day
      FROM gym_date AS d
      CROSS JOIN generate_series(0, 6) AS n(days_ago)
    ), registrations AS (
      SELECT (a.created_at AT TIME ZONE 'Africa/Addis_Ababa')::date AS day,
             COUNT(*)::integer AS member_count
      FROM accounts AS a
      CROSS JOIN gym_date AS d
      WHERE a.role = 'member'
        AND a.created_at >= ((d.today - 6)::timestamp AT TIME ZONE 'Africa/Addis_Ababa')
        AND a.created_at < ((d.today + 1)::timestamp AT TIME ZONE 'Africa/Addis_Ababa')
      GROUP BY 1
    )
    SELECT
      (SELECT COUNT(*)::integer
       FROM accounts
       WHERE role = 'member') AS "totalMembers",

      (SELECT COUNT(*)::integer
       FROM membership_plans
       WHERE is_active = TRUE) AS "activePlans",

      (SELECT COALESCE(SUM(amount_minor), 0)::text
       FROM payments) AS "totalCollectedMinor",

      (SELECT json_agg(
         json_build_object(
           'date', days.day::text,
           'count', COALESCE(registrations.member_count, 0)
         ) ORDER BY days.day
       )
       FROM days
       LEFT JOIN registrations USING (day)) AS "dailyRegistrations"
  `);

  res.set("Cache-Control", "no-store").json({
    currency: "ETB",
    ...summary,
  });
});
function parseReportDate(value) {
  if (typeof value !== "string" || !/^[1-9]\d{3}-\d{2}-\d{2}$/.test(value)) {
    return null;
  }

  const timestamp = Date.parse(`${value}T00:00:00Z`);

  if (!Number.isFinite(timestamp)) return null;

  return new Date(timestamp).toISOString().slice(0, 10) === value
    ? timestamp
    : null;
}

ownerRouter.get(
  "/reports/payments",
  requireAuth,
  requireOwner,
  async (req, res) => {
    const { from, to, page = "1" } = req.query;
    const fromDate = parseReportDate(from);
    const toDate = parseReportDate(to);

    if (fromDate === null || toDate === null || fromDate > toDate) {
      return res.status(400).json({
        message: "Enter valid from and to dates in YYYY-MM-DD order.",
      });
    }

    const daysInRange = (toDate - fromDate) / 86_400_000 + 1;

    if (daysInRange > 366) {
      return res.status(400).json({
        message: "Choose a date range of 366 days or fewer.",
      });
    }

    if (typeof page !== "string" || !/^[1-9][0-9]{0,5}$/.test(page)) {
      return res.status(400).json({ message: "Enter a valid page number." });
    }

    const pageNumber = Number(page);
    const pageSize = 25;

    const {
      rows: [report],
    } = await db.query(
      `WITH filtered AS (
       SELECT p.id AS "paymentId",
              p.paid_at AS "paidAt",
              p.amount_minor AS "amountMinor",
              p.method,
              m.plan_name AS "planName",
              a.full_name AS "memberName",
              (p.paid_at AT TIME ZONE 'Africa/Addis_Ababa')::date AS day
       FROM payments AS p
       JOIN memberships AS m ON m.id = p.membership_id
       JOIN accounts AS a ON a.id = m.member_id
       WHERE p.paid_at >= ($1::date::timestamp AT TIME ZONE 'Africa/Addis_Ababa')
         AND p.paid_at < (($2::date + 1)::timestamp AT TIME ZONE 'Africa/Addis_Ababa')
     ), daily AS (
       SELECT day, SUM("amountMinor") AS amount_minor
       FROM filtered
       GROUP BY day
     ), calendar AS (
       SELECT $1::date + day_offset AS day
       FROM generate_series(0, $2::date - $1::date) AS days(day_offset)
     ), payment_page AS (
       SELECT "paymentId", "paidAt", "amountMinor", method, "planName", "memberName"
       FROM filtered
       ORDER BY "paidAt" DESC, "paymentId" DESC
       LIMIT $3 OFFSET $4
     )
     SELECT
       (SELECT COALESCE(SUM("amountMinor"), 0)::text FROM filtered)
         AS "totalCollectedMinor",
       (SELECT COUNT(*)::integer FROM filtered) AS "paymentCount",
       (SELECT json_agg(
          json_build_object(
            'date', calendar.day::text,
            'amountMinor', COALESCE(daily.amount_minor, 0)::text
          ) ORDER BY calendar.day
        )
        FROM calendar LEFT JOIN daily USING (day)) AS "dailyRevenue",
       (SELECT COALESCE(
          json_agg(payment_page ORDER BY "paidAt" DESC, "paymentId" DESC),
          '[]'::json
        ) FROM payment_page) AS payments`,
      [from, to, pageSize, (pageNumber - 1) * pageSize],
    );

    res.set("Cache-Control", "no-store").json({
      currency: "ETB",
      from,
      to,
      page: pageNumber,
      hasMore: pageNumber * pageSize < report.paymentCount,
      ...report,
    });
  },
);
