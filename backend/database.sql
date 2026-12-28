CREATE DATABASE IF NOT EXISTS kantin_online
CHARACTER SET utf8mb4
COLLATE utf8mb4_unicode_ci;

USE kantin_online;

CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    role ENUM('mahasiswa', 'admin') DEFAULT 'mahasiswa',
    token_hash CHAR(64) UNIQUE,
    token_expires DATETIME,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE menu_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    price DECIMAL(12,2) NOT NULL,
    category VARCHAR(50) NOT NULL,
    description TEXT NOT NULL,
    art VARCHAR(50) NOT NULL,
    type ENUM('food', 'drink') NOT NULL
);

CREATE TABLE orders (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    code VARCHAR(30) UNIQUE,
    customer_name VARCHAR(100) NOT NULL,
    nim VARCHAR(30) NOT NULL,
    pickup_time VARCHAR(20) NOT NULL,
    payment_method VARCHAR(50) NOT NULL,
    payment_status VARCHAR(50) NOT NULL,
    note TEXT NOT NULL,
    total DECIMAL(12,2) NOT NULL,
    status VARCHAR(50) NOT NULL,
    created_at VARCHAR(40) NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id)
);

CREATE TABLE order_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    order_id INT NOT NULL,
    product_name VARCHAR(100) NOT NULL,
    price DECIMAL(12,2) NOT NULL,
    qty INT NOT NULL,
    option_label VARCHAR(50) NOT NULL,
    FOREIGN KEY (order_id)
        REFERENCES orders(id)
        ON DELETE CASCADE
);

INSERT INTO users (name, username, password, role)
VALUES
(
    'Mahasiswa',
    'mahasiswa',
    '$2y$12$7LEqzzLQdGF73Iq2GWmevu.XtlGHvk4gv16gTWa/AumJV2KI2qIHK',
    'mahasiswa'
),
(
    'Administrator',
    'admin',
    '$2y$12$9X2ay0dEF7VNHvub/psxCu3Me9Y1FzrItBeFAsO0d.QyVAzIFhXpS',
    'admin'
);

INSERT INTO menu_items
(name, price, category, description, art, type)
VALUES
('Ayam geprek', 15000, 'Makanan',
 'Ayam goreng tepung dengan sambal bawang, nasi hangat, dan lalapan segar.',
 'plate', 'food'),

('Mie ayam', 13000, 'Makanan',
 'Mie kenyal dengan topping ayam kecap, sawi, dan kuah kaldu.',
 'bowl', 'food'),

('Nasi goreng', 14000, 'Makanan',
 'Nasi goreng bumbu kampung dengan telur dan kerupuk.',
 'plate', 'food'),

('Soto ayam', 14000, 'Makanan',
 'Soto ayam kuah bening dengan suwiran ayam dan telur.',
 'bowl', 'food'),

('Es teh manis', 5000, 'Minuman',
 'Teh seduh segar dengan gula dan es batu.',
 'tea', 'drink'),

('Kopi susu', 12000, 'Minuman',
 'Kopi dengan susu segar.',
 'coffee', 'drink'),

('Es jeruk', 6000, 'Minuman',
 'Perasan jeruk asli dengan es batu.',
 'tea', 'drink'),

('Teh tarik', 8000, 'Minuman',
 'Teh susu kental dengan buih lembut.',
 'coffee', 'drink');