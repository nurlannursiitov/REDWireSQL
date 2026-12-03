-- Redwire: база данных интернет-магазина электроники (PostgreSQL 16)
-- Скрипт создаёт все таблицы и заполняет их демо-данными.
-- ВНИМАНИЕ: повторный запуск удаляет таблицы и все данные в них, затем создаёт заново.
-- Демо-аккаунты: покупатель aigerim@mail.kz / demo1234, администратор admin@redwire.kz / admin1234.

DROP TABLE IF EXISTS support_tickets, reviews, payment_transactions, payments, order_items, orders, customers, products, brands, categories CASCADE;

CREATE TABLE categories (
  category_id SERIAL PRIMARY KEY,
  name        VARCHAR(80) NOT NULL UNIQUE,
  parent_id   INTEGER REFERENCES categories(category_id) ON DELETE SET NULL
);

CREATE TABLE brands (
  brand_id SERIAL PRIMARY KEY,
  name     VARCHAR(60) NOT NULL UNIQUE,
  country  VARCHAR(60)
);

CREATE TABLE products (
  product_id      SERIAL PRIMARY KEY,
  name            VARCHAR(150) NOT NULL,
  category_id     INTEGER NOT NULL REFERENCES categories(category_id) ON DELETE RESTRICT,
  brand_id        INTEGER NOT NULL REFERENCES brands(brand_id) ON DELETE RESTRICT,
  price           NUMERIC(12,2) NOT NULL CHECK (price >= 0),
  stock           INTEGER NOT NULL DEFAULT 0 CHECK (stock >= 0),
  warranty_months SMALLINT NOT NULL DEFAULT 12
);

-- Покупатели и учётные записи. У гостя password_hash = NULL.
-- Пароль хранится как 'соль$SHA-256(соль:пароль)'; на реальном сервере — bcrypt/argon2.
CREATE TABLE customers (
  customer_id   SERIAL PRIMARY KEY,
  full_name     VARCHAR(120) NOT NULL,
  email         VARCHAR(120) NOT NULL UNIQUE,
  phone         VARCHAR(20),
  city          VARCHAR(60),
  registered_at DATE NOT NULL DEFAULT CURRENT_DATE,
  role          VARCHAR(10) NOT NULL DEFAULT 'customer' CHECK (role IN ('customer','admin')),
  password_hash VARCHAR(100)
);

CREATE TABLE orders (
  order_id         SERIAL PRIMARY KEY,
  customer_id      INTEGER NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
  order_date       DATE NOT NULL DEFAULT CURRENT_DATE,
  status           VARCHAR(12) NOT NULL DEFAULT 'new'
                   CHECK (status IN ('new','paid','shipped','delivered','cancelled')),
  delivery_address TEXT NOT NULL,
  payment_method   VARCHAR(12) NOT NULL
                   CHECK (payment_method IN ('card','kaspi','installment','cash'))
);

CREATE TABLE order_items (
  order_id   INTEGER REFERENCES orders(order_id) ON DELETE CASCADE,
  product_id INTEGER REFERENCES products(product_id) ON DELETE RESTRICT,
  quantity   INTEGER NOT NULL CHECK (quantity > 0),
  unit_price NUMERIC(12,2) NOT NULL CHECK (unit_price >= 0),
  PRIMARY KEY (order_id, product_id)
);

CREATE TABLE payments (
  payment_id SERIAL PRIMARY KEY,
  order_id   INTEGER NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
  amount     NUMERIC(12,2) NOT NULL CHECK (amount > 0),
  method     VARCHAR(12) NOT NULL,
  paid_at    DATE NOT NULL
);

-- Каждая попытка оплаты. Номер карты и CVV не хранятся — только маска.
CREATE TABLE payment_transactions (
  txn_id        SERIAL PRIMARY KEY,
  order_id      INTEGER NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
  amount        NUMERIC(12,2) NOT NULL CHECK (amount > 0),
  method        VARCHAR(12) NOT NULL,
  card_mask     VARCHAR(20),
  status        VARCHAR(10) NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending','success','failed')),
  error_message TEXT,
  created_at    DATE NOT NULL DEFAULT CURRENT_DATE
);

CREATE TABLE reviews (
  review_id   SERIAL PRIMARY KEY,
  product_id  INTEGER NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
  customer_id INTEGER NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
  rating      SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment     TEXT,
  created_at  DATE NOT NULL DEFAULT CURRENT_DATE,
  UNIQUE (product_id, customer_id)
);

CREATE TABLE support_tickets (
  ticket_id   SERIAL PRIMARY KEY,
  customer_id INTEGER REFERENCES customers(customer_id) ON DELETE SET NULL,
  name        VARCHAR(120) NOT NULL,
  email       VARCHAR(120) NOT NULL,
  subject     VARCHAR(60),
  message     TEXT NOT NULL,
  status      VARCHAR(10) NOT NULL DEFAULT 'open'
              CHECK (status IN ('open','answered','closed')),
  created_at  DATE NOT NULL DEFAULT CURRENT_DATE
);

INSERT INTO categories (category_id, name, parent_id) VALUES
  (1, 'Смартфоны', NULL),
  (2, 'Ноутбуки', NULL),
  (3, 'Аудио', NULL),
  (4, 'Наушники', 3),
  (5, 'Телевизоры', NULL),
  (6, 'Аксессуары', NULL);

INSERT INTO brands (brand_id, name, country) VALUES
  (1, 'Apple', 'США'),
  (2, 'Samsung', 'Южная Корея'),
  (3, 'Xiaomi', 'Китай'),
  (4, 'Lenovo', 'Китай'),
  (5, 'Sony', 'Япония'),
  (6, 'ASUS', 'Тайвань'),
  (7, 'LG', 'Южная Корея'),
  (8, 'Anker', 'Китай');

INSERT INTO products (product_id, name, category_id, brand_id, price, stock, warranty_months) VALUES
  (1, 'iPhone 16 128 ГБ', 1, 1, 459990, 14, 12),
  (2, 'Galaxy S25 256 ГБ', 1, 2, 419990, 9, 12),
  (3, 'Redmi Note 14 Pro', 1, 3, 159990, 31, 12),
  (4, 'MacBook Air 13 M3', 2, 1, 619990, 6, 12),
  (5, 'ThinkPad E14 Gen 6', 2, 4, 389990, 11, 24),
  (6, 'ASUS Vivobook 15', 2, 6, 279990, 0, 12),
  (7, 'Sony WH-1000XM5', 4, 5, 179990, 18, 12),
  (8, 'AirPods Pro 2', 4, 1, 129990, 25, 12),
  (9, 'Galaxy Buds3', 4, 2, 69990, 4, 12),
  (10, 'Sony SRS-XB100', 3, 5, 29990, 40, 12),
  (11, 'LG OLED55C4', 5, 7, 749990, 3, 24),
  (12, 'Samsung QE50Q60D', 5, 2, 289990, 7, 24),
  (13, 'Xiaomi TV A 43', 5, 3, 139990, 12, 12),
  (14, 'Anker PowerCore 20000', 6, 8, 19990, 60, 18),
  (15, 'Anker Nano 65W', 6, 8, 14990, 2, 18),
  (16, 'Xiaomi Smart Band 9', 6, 3, 21990, 35, 12);

INSERT INTO customers (customer_id, full_name, email, phone, city, registered_at, role, password_hash) VALUES
  (1, 'Айгерим Сапарова', 'aigerim@mail.kz', '+77011234567', 'Алматы', '2025-03-12', 'customer', 'seed1$83065f3b836e8dbea0fdd04caface2da37e7df913f2b1d4f421249a5bb74a34d'),
  (2, 'Данияр Ахметов', 'daniyar@mail.kz', '+77027654321', 'Астана', '2025-05-02', 'customer', 'seed2$66eb49dba07b5bbd563bc9090e8aa8e3fabc42d88928ad7b9ec18add1aa650cf'),
  (3, 'Елена Ким', 'elena.kim@mail.kz', '+77051112233', 'Алматы', '2025-07-19', 'customer', 'seed3$1263b7f615aeb31f502392b6e59c8b822dc43829f479d5963e4a224b5bfdbd6f'),
  (4, 'Нурлан Жумабаев', 'nurlan@mail.kz', '+77073334455', 'Шымкент', '2025-09-01', 'customer', 'seed4$85bc9964c8bc0bbd108f56f5812ffb7b32fc53cc2c26b1dcad3d5cd8284b4277'),
  (5, 'Мария Петрова', 'm.petrova@mail.kz', '+77085556677', 'Караганда', '2026-01-15', 'customer', 'seed5$3a2ebc085733cfcc306c315fb475edae66c1d38dc2cb0d905e4f3840f6c6e837'),
  (6, 'Арман Тулегенов', 'arman.t@mail.kz', '+77019998877', 'Астана', '2026-02-28', 'customer', 'seed6$d579cf5155f6311b2704791f782ed90721d28a496f22f602913b454aa94064da'),
  (7, 'Сабина Омарова', 'sabina@mail.kz', '+77024445566', 'Кызылорда', '2026-04-10', 'customer', 'seed7$1ebd2fe2122123f2cedd31bf5f7f197a41411146050e8d254846107ef8d9010e'),
  (8, 'Илья Смирнов', 'ilya.s@mail.kz', '+77052223344', 'Алматы', '2026-06-03', 'customer', 'seed8$55bbb19f1d10eedeffc1a08e8454ec561623000a4f5fa2f868236edc8f27e3fd'),
  (9, 'Администратор Redwire', 'admin@redwire.kz', '+77000000000', 'Алматы', '2025-01-01', 'admin', 'seed9$e43907b02fc0897500d4cb442c319fe56cc5b8c77278c41a538b73056c76fc84');

INSERT INTO orders (order_id, customer_id, order_date, status, delivery_address, payment_method) VALUES
  (1, 1, '2026-01-10', 'delivered', 'Алматы, пр. Абая 10', 'card'),
  (2, 2, '2026-01-22', 'delivered', 'Астана, ул. Кенесары 5', 'kaspi'),
  (3, 3, '2026-02-14', 'delivered', 'Алматы, ул. Сатпаева 30', 'card'),
  (4, 1, '2026-03-03', 'delivered', 'Алматы, пр. Абая 10', 'installment'),
  (5, 4, '2026-04-18', 'cancelled', 'Шымкент, ул. Тауке хана 7', 'kaspi'),
  (6, 5, '2026-05-25', 'delivered', 'Караганда, ул. Бухар-жырау 44', 'cash'),
  (7, 2, '2026-06-30', 'delivered', 'Астана, ул. Кенесары 5', 'kaspi'),
  (8, 6, '2026-08-08', 'delivered', 'Астана, пр. Мангилик Ел 21', 'card'),
  (9, 3, '2026-09-12', 'shipped', 'Алматы, ул. Сатпаева 30', 'kaspi'),
  (10, 7, '2026-10-05', 'paid', 'Кызылорда, ул. Ауэзова 12', 'card'),
  (11, 1, '2026-11-02', 'paid', 'Алматы, пр. Абая 10', 'installment'),
  (12, 4, '2026-11-20', 'new', 'Шымкент, ул. Тауке хана 7', 'card');

INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
  (1, 1, 1, 459990),
  (1, 8, 1, 129990),
  (2, 5, 1, 389990),
  (2, 14, 2, 19990),
  (3, 7, 1, 179990),
  (3, 10, 2, 29990),
  (4, 4, 1, 619990),
  (4, 15, 1, 14990),
  (5, 11, 1, 749990),
  (6, 3, 2, 159990),
  (6, 16, 1, 21990),
  (7, 12, 1, 289990),
  (7, 9, 1, 69990),
  (8, 2, 1, 419990),
  (8, 9, 1, 69990),
  (8, 14, 1, 19990),
  (9, 13, 1, 139990),
  (9, 8, 1, 129990),
  (10, 3, 1, 159990),
  (10, 16, 2, 21990),
  (11, 7, 1, 179990),
  (11, 14, 1, 19990),
  (12, 1, 1, 459990),
  (12, 10, 1, 29990);

INSERT INTO payments (payment_id, order_id, amount, method, paid_at) VALUES
  (1, 1, 589980, 'card', '2026-01-10'),
  (2, 2, 429970, 'kaspi', '2026-01-22'),
  (3, 3, 239970, 'card', '2026-02-14'),
  (4, 4, 634980, 'installment', '2026-03-03'),
  (5, 6, 341970, 'cash', '2026-05-27'),
  (6, 7, 359980, 'kaspi', '2026-06-30'),
  (7, 8, 509970, 'card', '2026-08-08'),
  (8, 9, 269980, 'kaspi', '2026-09-12'),
  (9, 10, 203970, 'card', '2026-10-05'),
  (10, 11, 199980, 'installment', '2026-11-02');

INSERT INTO payment_transactions (txn_id, order_id, amount, method, card_mask, status, error_message, created_at) VALUES
  (1, 1, 589980, 'card', '**** 4242', 'success', NULL, '2026-01-10'),
  (2, 2, 429970, 'kaspi', NULL, 'success', NULL, '2026-01-22'),
  (3, 3, 239970, 'card', '**** 5100', 'success', NULL, '2026-02-14'),
  (4, 4, 634980, 'installment', '**** 0366', 'success', NULL, '2026-03-03'),
  (5, 6, 341970, 'cash', NULL, 'success', NULL, '2026-05-27'),
  (6, 7, 359980, 'kaspi', NULL, 'success', NULL, '2026-06-30'),
  (7, 8, 509970, 'card', '**** 5100', 'success', NULL, '2026-08-08'),
  (8, 9, 269980, 'kaspi', NULL, 'success', NULL, '2026-09-12'),
  (9, 10, 203970, 'card', '**** 4242', 'success', NULL, '2026-10-05'),
  (10, 11, 199980, 'installment', '**** 1881', 'success', NULL, '2026-11-02'),
  (11, 12, 489980, 'card', '**** 0002', 'failed', 'Недостаточно средств', '2026-11-20');

INSERT INTO reviews (review_id, product_id, customer_id, rating, comment, created_at) VALUES
  (1, 1, 1, 5, 'Отличная камера', '2026-01-20'),
  (2, 8, 1, 4, 'Хорошее шумоподавление', '2026-01-21'),
  (3, 5, 2, 5, 'Удобная клавиатура', '2026-02-01'),
  (4, 7, 3, 5, 'Лучшие наушники', '2026-02-25'),
  (5, 10, 3, 3, 'Тихо для улицы', '2026-02-26'),
  (6, 4, 1, 5, 'Долго держит заряд', '2026-03-15'),
  (7, 3, 5, 4, 'Цена-качество', '2026-06-02'),
  (8, 12, 2, 4, 'Яркий экран', '2026-07-10'),
  (9, 2, 6, 5, 'Быстрый', '2026-08-20'),
  (10, 9, 6, 2, 'Выпадают из ушей', '2026-08-22');

INSERT INTO support_tickets (ticket_id, customer_id, name, email, subject, message, status, created_at) VALUES
  (1, 3, 'Елена Ким', 'elena.kim@mail.kz', 'Доставка', 'Когда приедет заказ № 9?', 'answered', '2026-09-14'),
  (2, 4, 'Нурлан Жумабаев', 'nurlan@mail.kz', 'Оплата', 'Карта не прошла, можно оплатить через Kaspi?', 'open', '2026-11-21');

-- Счётчики SERIAL продолжают нумерацию после демо-данных
SELECT setval(pg_get_serial_sequence('categories', 'category_id'), COALESCE((SELECT MAX(category_id) FROM categories), 1));
SELECT setval(pg_get_serial_sequence('brands', 'brand_id'), COALESCE((SELECT MAX(brand_id) FROM brands), 1));
SELECT setval(pg_get_serial_sequence('products', 'product_id'), COALESCE((SELECT MAX(product_id) FROM products), 1));
SELECT setval(pg_get_serial_sequence('customers', 'customer_id'), COALESCE((SELECT MAX(customer_id) FROM customers), 1));
SELECT setval(pg_get_serial_sequence('orders', 'order_id'), COALESCE((SELECT MAX(order_id) FROM orders), 1));
SELECT setval(pg_get_serial_sequence('payments', 'payment_id'), COALESCE((SELECT MAX(payment_id) FROM payments), 1));
SELECT setval(pg_get_serial_sequence('payment_transactions', 'txn_id'), COALESCE((SELECT MAX(txn_id) FROM payment_transactions), 1));
SELECT setval(pg_get_serial_sequence('reviews', 'review_id'), COALESCE((SELECT MAX(review_id) FROM reviews), 1));
SELECT setval(pg_get_serial_sequence('support_tickets', 'ticket_id'), COALESCE((SELECT MAX(ticket_id) FROM support_tickets), 1));
