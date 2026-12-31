const { Pool } = require("pg");

// A pool keeps a few database connections open and reuses them for every request.
// The settings come from environment variables: on AWS, ECS fills them in from
// Secrets Manager. The values after || are only for running on your computer.
const pool = new Pool({
  host: process.env.DB_HOST || "localhost",
  port: Number(process.env.DB_PORT) || 5432,
  user: process.env.DB_USER || "postgres",
  password: process.env.DB_PASSWORD || "postgres",
  database: process.env.DB_NAME || "events",
  // Give up after 10 seconds if the database can't be reached.
  connectionTimeoutMillis: 10000,
  // Why: RDS only accepts encrypted connections by default, so DB_SSL=true turns SSL on.
  // rejectUnauthorized: false skips the certificate check, because Node doesn't trust
  // the RDS certificate authority by default. That's fine for a demo.
  //
  // In production: add the RDS certificate bundle to the image and check the certificate:
  //   ssl: { ca: fs.readFileSync('global-bundle.pem', 'utf8') }
  // https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.SSL.html
  ssl: process.env.DB_SSL === "true" ? { rejectUnauthorized: false } : false,
});

// Without this handler, a dropped idle connection would crash the process.
pool.on("error", (err) =>
  console.error("Database connection error:", err.message),
);

// Create the table when the backend starts. IF NOT EXISTS keeps existing data safe.
// Bigger apps use a migration tool for this.
async function initDB() {
  // The lock stops backends that start at the same time from clashing over the table.
  await pool.query(`
    SELECT pg_advisory_xact_lock(1);
    CREATE TABLE IF NOT EXISTS events (
      id SERIAL PRIMARY KEY,
      title VARCHAR(255) NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      location VARCHAR(255) NOT NULL,
      event_date TIMESTAMPTZ NOT NULL,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
}

module.exports = { pool, initDB };
