import "dotenv/config";
import pg from "pg";
console.log('PostgreSQL settings:', {
  folder: process.cwd(),
  host: process.env.PGHOST,
  port: process.env.PGPORT,
  database: process.env.PGDATABASE,
  user: process.env.PGUSER,
});
export const db = new pg.Pool({
  connectionTimeoutMillis: 5000,
});
