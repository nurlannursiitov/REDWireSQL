// Сервер магазина Redwire.
// 1) Отдаёт сайт (папка public) по адресу http://localhost:3000
// 2) Читает и сохраняет данные магазина в базе PostgreSQL (ту же базу видно в pgAdmin 4)
// Настройки подключения — в файле db-config.json рядом с этим файлом.

const http = require('http');
const fs = require('fs');
const path = require('path');
const { Pool, types } = require('pg');

// Числа NUMERIC отдаём как числа, а даты DATE — как строку 'ГГГГ-ММ-ДД' (так ждёт сайт)
types.setTypeParser(1700, v => v === null ? null : parseFloat(v)); // numeric
types.setTypeParser(20, v => v === null ? null : parseInt(v, 10)); // bigint
types.setTypeParser(1082, v => v);                                  // date

const cfg = JSON.parse(fs.readFileSync(path.join(__dirname, 'db-config.json'), 'utf8'));
const PORT = Number(process.env.PORT || cfg.serverPort || 3000);
const pool = new Pool({ host: cfg.host, port: cfg.port, database: cfg.database, user: cfg.user, password: cfg.password });

const TABLES = ['categories', 'brands', 'products', 'customers', 'orders', 'order_items',
  'payments', 'payment_transactions', 'reviews', 'support_tickets'];
const ORDER_BY = { order_items: 'order_id, product_id' };
const INIT_SQL = path.join(__dirname, 'init.sql');

// Заменяем плейсхолдеры ? (как в сайте) на $1, $2 ... (как в PostgreSQL), пропуская строки в кавычках
function toPg(sql) {
  let n = 0, out = '', q = false;
  for (const ch of sql) {
    if (ch === "'") q = !q;
    out += (!q && ch === '?') ? '$' + (++n) : ch;
  }
  return out;
}

// Разрешаем с сайта только изменение данных: INSERT, UPDATE, DELETE в таблицах магазина
function checkWrite(sql) {
  const s = sql.replace(/'(?:[^']|'')*'/g, "''").replace(/--[^\n]*/g, '').trim();
  if (!/^(INSERT|UPDATE|DELETE)\b/i.test(s)) return 'Разрешены только INSERT, UPDATE и DELETE';
  if (/\b(DROP|ALTER|TRUNCATE|CREATE|GRANT|REVOKE|COPY|DO|CALL|EXECUTE|pg_\w+)\b/i.test(s)) return 'Такая команда запрещена';
  const stmts = s.split(';').map(x => x.trim()).filter(Boolean);
  if (stmts.some(x => !/^(INSERT|UPDATE|DELETE)\b/i.test(x))) return 'Разрешены только INSERT, UPDATE и DELETE';
  return null;
}

async function readAll() {
  const out = {};
  for (const t of TABLES) {
    const { rows } = await pool.query(`SELECT * FROM ${t} ORDER BY ${ORDER_BY[t] || 1}`);
    out[t] = rows;
  }
  return out;
}

async function runInit() {
  await pool.query(fs.readFileSync(INIT_SQL, 'utf8'));
}

async function ensureSchema() {
  const { rows } = await pool.query("SELECT to_regclass('public.customers') AS t");
  if (!rows[0].t) {
    console.log('Таблиц ещё нет — создаю их и заполняю демо-данными (init.sql)...');
    await runInit();
  }
}

function send(res, code, data, type = 'application/json; charset=utf-8') {
  res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store' });
  res.end(type.startsWith('application/json') ? JSON.stringify(data) : data);
}

function body(req) {
  return new Promise((ok, fail) => {
    let b = '';
    req.on('data', c => { b += c; if (b.length > 1e6) req.destroy(); });
    req.on('end', () => { try { ok(JSON.parse(b || '{}')); } catch (e) { fail(e); } });
  });
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  try {
    if (req.method === 'GET' && url.pathname === '/api/db') return send(res, 200, await readAll());

    if (req.method === 'POST' && url.pathname === '/api/sql') {
      const { sql, params = [] } = await body(req);
      const bad = typeof sql !== 'string' ? 'Нет запроса' : checkWrite(sql);
      if (bad) return send(res, 400, { error: bad });
      const r = params.length ? await pool.query(toPg(sql), params) : await pool.query(sql);
      const count = [].concat(r).reduce((a, x) => a + (x.rowCount || 0), 0);
      console.log(new Date().toLocaleTimeString('ru-RU'), '·', sql.replace(/\s+/g, ' ').slice(0, 120), '→ строк:', count);
      return send(res, 200, { rowCount: count });
    }

    if (req.method === 'POST' && url.pathname === '/api/reset') {
      await runInit();
      console.log('База восстановлена из init.sql');
      return send(res, 200, await readAll());
    }

    if (req.method === 'GET' && (url.pathname === '/' || url.pathname === '/index.html')) {
      return send(res, 200, fs.readFileSync(path.join(__dirname, 'public', 'index.html')), 'text/html; charset=utf-8');
    }
    send(res, 404, { error: 'Не найдено' });
  } catch (e) {
    console.error('Ошибка:', e.message);
    send(res, 500, { error: e.message });
  }
});

(async () => {
  try {
    await pool.query('SELECT 1');
  } catch (e) {
    console.error('\nНе удалось подключиться к PostgreSQL:', e.message);
    console.error('Проверьте db-config.json (пароль, имя базы) и что PostgreSQL запущен.\n');
    process.exit(1);
  }
  await ensureSchema();
  // Слушаем только этот компьютер: сервер принимает SQL-команды и не должен быть доступен из сети
  server.listen(PORT, '127.0.0.1', () => {
    console.log(`\nRedwire работает: http://localhost:${PORT}`);
    console.log(`База: ${cfg.database} на ${cfg.host}:${cfg.port} (пользователь ${cfg.user})\n`);
  });
})();
