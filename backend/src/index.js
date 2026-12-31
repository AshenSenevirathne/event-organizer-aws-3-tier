const express = require('express');
const { pool, initDB } = require('./db');

// Port 5000 by default. The same port is used in the Dockerfile and on AWS.
const app = express();
const PORT = process.env.PORT || 5000;

// Read JSON request bodies into req.body.
// CORS isn't needed: nginx serves the page and the API from the same address.
app.use(express.json());

// Health check: a quick way to see that the API is running. It doesn't use the database.
app.get('/api/health', (req, res) => {
  res.json({ status: 'ok' });
});

// List all events, earliest date first.
app.get('/api/events', async (req, res) => {
  const { rows } = await pool.query('SELECT * FROM events ORDER BY event_date');
  res.json(rows);
});

// Create an event.
app.post('/api/events', async (req, res) => {
  // Never trust the browser: keep only text values, without spaces at the ends.
  const body = req.body || {};
  const [title, location, description] = ['title', 'location', 'description'].map((key) =>
    typeof body[key] === 'string' ? body[key].trim() : ''
  );
  // A missing or wrong date becomes an invalid date, which is rejected below.
  const date = new Date(body.event_date || NaN);

  // 400 means the request is wrong, so the user can fix it and try again.
  if (!title || !location || Number.isNaN(date.getTime())) {
    return res.status(400).json({ error: 'Title, location and a valid date are required' });
  }
  if (title.length > 255 || location.length > 255) {
    return res.status(400).json({ error: 'Title and location must be 255 characters or fewer' });
  }

  // $1 to $4 are filled in by the database driver, which prevents SQL injection.
  const { rows } = await pool.query(
    `INSERT INTO events (title, description, location, event_date)
     VALUES ($1, $2, $3, $4) RETURNING *`,
    [title, description, location, date.toISOString()]
  );
  // 201 means created. Send the new event back, including its id.
  res.status(201).json(rows[0]);
});

// Express 5 forwards errors from async handlers here.
// It logs server errors, but hides their details from the user.
// It must come after the routes and keep all four parameters.
app.use((err, req, res, next) => {
  const status = err.status || 500;
  if (status >= 500) console.error(err);
  res.status(status).json({ error: status >= 500 ? 'Internal server error' : err.message });
});

// Prepare the database first, then start the server. If the database fails, exit
// with an error, so ECS sees that the task stopped and starts a new one.
initDB()
  .then(() => app.listen(PORT, () => console.log(`Backend running on port ${PORT}`)))
  .catch((err) => {
    console.error('Failed to initialize database:', err);
    process.exit(1);
  });
