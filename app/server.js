'use strict';

const express   = require('express');
const mysql     = require('mysql2/promise');
const cors      = require('cors');
const path      = require('path');
const helmet    = require('helmet');

const app = express();

/* ─── Middleware ─────────────────────────────────────── */
app.use(helmet({ contentSecurityPolicy: false }));
app.use(cors());
app.use(express.json({ limit: '1mb' }));
app.use(express.static(path.join(__dirname, 'public')));

/* ─── DB Connection Pool ─────────────────────────────── */
const pool = mysql.createPool({
  host:            process.env.DB_HOST     || 'localhost',
  user:            process.env.DB_USER     || 'todo_user',
  password:        process.env.DB_PASSWORD || 'password',
  database:        process.env.DB_NAME     || 'tododb',
  port:     parseInt(process.env.DB_PORT   || '3306'),
  waitForConnections: true,
  connectionLimit:    10,
  queueLimit:          0,
});

/* ─── Init DB Schema ─────────────────────────────────── */
async function initDB() {
  const conn = await pool.getConnection();
  try {
    await conn.execute(`
      CREATE TABLE IF NOT EXISTS todos (
        id          INT AUTO_INCREMENT PRIMARY KEY,
        title       VARCHAR(255)                           NOT NULL,
        description TEXT,
        completed   TINYINT(1)                             NOT NULL DEFAULT 0,
        priority    ENUM('low','medium','high')            NOT NULL DEFAULT 'medium',
        created_at  DATETIME                               NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at  DATETIME                               NOT NULL DEFAULT CURRENT_TIMESTAMP
                        ON UPDATE CURRENT_TIMESTAMP,
        INDEX idx_completed (completed),
        INDEX idx_priority  (priority)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    `);
    console.log('[DB] Schema ready');
  } finally {
    conn.release();
  }
}

/* ─── Health Check ───────────────────────────────────── */
app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'healthy', db: 'connected' });
  } catch (err) {
    res.status(503).json({ status: 'unhealthy', db: err.message });
  }
});

/* ─── GET /api/todos ─────────────────────────────────── */
app.get('/api/todos', async (_req, res) => {
  try {
    const [rows] = await pool.execute(
      'SELECT * FROM todos ORDER BY created_at DESC'
    );
    res.json(rows);
  } catch (err) {
    console.error('[GET /api/todos]', err.message);
    res.status(500).json({ error: 'Failed to fetch todos' });
  }
});

/* ─── POST /api/todos ────────────────────────────────── */
app.post('/api/todos', async (req, res) => {
  const { title, description = '', priority = 'medium' } = req.body;
  if (!title || typeof title !== 'string' || !title.trim()) {
    return res.status(400).json({ error: 'title is required' });
  }
  if (!['low', 'medium', 'high'].includes(priority)) {
    return res.status(400).json({ error: 'invalid priority' });
  }
  try {
    const [result] = await pool.execute(
      'INSERT INTO todos (title, description, priority) VALUES (?, ?, ?)',
      [title.trim(), description.trim(), priority]
    );
    const [rows] = await pool.execute('SELECT * FROM todos WHERE id = ?', [result.insertId]);
    res.status(201).json(rows[0]);
  } catch (err) {
    console.error('[POST /api/todos]', err.message);
    res.status(500).json({ error: 'Failed to create todo' });
  }
});

/* ─── PUT /api/todos/:id ─────────────────────────────── */
app.put('/api/todos/:id', async (req, res) => {
  const id = parseInt(req.params.id, 10);
  const { title, description = '', completed = false, priority = 'medium' } = req.body;
  if (!title || typeof title !== 'string' || !title.trim()) {
    return res.status(400).json({ error: 'title is required' });
  }
  try {
    const [result] = await pool.execute(
      'UPDATE todos SET title=?, description=?, completed=?, priority=? WHERE id=?',
      [title.trim(), description.trim(), completed ? 1 : 0, priority, id]
    );
    if (result.affectedRows === 0) return res.status(404).json({ error: 'Todo not found' });
    const [rows] = await pool.execute('SELECT * FROM todos WHERE id = ?', [id]);
    res.json(rows[0]);
  } catch (err) {
    console.error('[PUT /api/todos/:id]', err.message);
    res.status(500).json({ error: 'Failed to update todo' });
  }
});

/* ─── PATCH /api/todos/:id/toggle ───────────────────── */
app.patch('/api/todos/:id/toggle', async (req, res) => {
  const id = parseInt(req.params.id, 10);
  try {
    const [result] = await pool.execute(
      'UPDATE todos SET completed = NOT completed WHERE id = ?', [id]
    );
    if (result.affectedRows === 0) return res.status(404).json({ error: 'Todo not found' });
    const [rows] = await pool.execute('SELECT * FROM todos WHERE id = ?', [id]);
    res.json(rows[0]);
  } catch (err) {
    console.error('[PATCH /api/todos/:id/toggle]', err.message);
    res.status(500).json({ error: 'Failed to toggle todo' });
  }
});

/* ─── DELETE /api/todos/:id ──────────────────────────── */
app.delete('/api/todos/:id', async (req, res) => {
  const id = parseInt(req.params.id, 10);
  try {
    const [result] = await pool.execute('DELETE FROM todos WHERE id = ?', [id]);
    if (result.affectedRows === 0) return res.status(404).json({ error: 'Todo not found' });
    res.json({ message: 'Deleted successfully', id });
  } catch (err) {
    console.error('[DELETE /api/todos/:id]', err.message);
    res.status(500).json({ error: 'Failed to delete todo' });
  }
});

/* ─── 404 fallback → SPA ─────────────────────────────── */
app.use((_req, res) => res.sendFile(path.join(__dirname, 'public', 'index.html')));

/* ─── Start ──────────────────────────────────────────── */
const PORT = parseInt(process.env.PORT || '3000', 10);

initDB()
  .then(() => {
    app.listen(PORT, '0.0.0.0', () =>
      console.log(`[Server] Listening on port ${PORT}`)
    );
  })
  .catch(err => {
    console.error('[Server] Failed to init DB:', err.message);
    process.exit(1);
  });
