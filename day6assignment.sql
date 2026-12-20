-- DAY6 SET1
-- The retail sales team needs daily and monthly reports from orders, order_items, customers and products
-- tables.

CREATE DATABASE IF NOT EXISTS retail_db;
USE retail_db;

DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    customer_name VARCHAR(50),
    city VARCHAR(50)
);

CREATE TABLE products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(50),
    category VARCHAR(50),
    price DECIMAL(10,2)
);

CREATE TABLE orders (
    order_id INT PRIMARY KEY,
    customer_id INT,
    order_date DATE,
    discount DECIMAL(10,2) NULL,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE order_items (
    item_id INT PRIMARY KEY,
    order_id INT,
    product_id INT,
    quantity INT,
    unit_price DECIMAL(10,2),
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

CREATE TABLE payments (
    payment_id INT PRIMARY KEY,
    order_id INT,
    amount DECIMAL(10,2),
    payment_date DATE,
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);

INSERT INTO customers VALUES
(1,'Arun','Chennai'),
(2,'Bala','Mumbai'),
(3,'Charan','Chennai'),
(4,'Divya','Delhi'),
(5,'Esha','Mumbai'),
(6,'Farhan','Delhi');

INSERT INTO products VALUES
(1,'Headphones','Electronics',500),
(2,'Mouse','Electronics',200),
(3,'Notebook','Stationery',150),
(4,'Smart Watch','Electronics',1000),
(5,'Pen Set','Stationery',100);

INSERT INTO orders VALUES
(1,1,'2026-01-05',50),
(2,1,'2026-01-20',NULL),
(3,1,'2026-02-03',NULL),
(4,1,'2026-02-14',100),
(5,2,'2026-01-05',NULL),
(6,2,'2026-02-10',20),
(7,3,'2026-02-14',NULL),
(8,4,'2026-03-01',NULL),
(9,4,'2026-03-02',10),
(10,5,'2026-03-02',NULL);

INSERT INTO order_items VALUES
(1,1,1,2,500),(2,1,2,1,200),
(3,2,1,1,500),(4,2,3,3,150),
(5,3,2,2,200),
(6,4,4,1,1000),
(7,5,3,2,150),(8,5,1,1,500),
(9,6,5,4,100),
(10,7,1,2,500),
(11,8,4,1,1000),(12,8,2,1,200),
(13,9,5,2,100),
(14,10,3,1,150);

INSERT INTO payments VALUES
(1,1,1200,'2026-01-05'),
(2,2,950,'2026-01-20'),
(3,3,400,'2026-02-03'),
(4,4,1000,'2026-02-14'),
(5,5,800,'2026-01-06'),
(6,6,400,'2026-02-10'),
(7,7,1000,'2026-02-14'),
(8,8,1200,'2026-03-01'),
(9,9,200,'2026-03-02');


-- Query 1: Top-5 products by revenue
SELECT p.product_name,
       SUM(oi.quantity * oi.unit_price) AS revenue
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
GROUP BY p.product_id, p.product_name
ORDER BY revenue DESC
LIMIT 5;


-- Query 2: Month-wise sales
SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
       SUM(oi.quantity * oi.unit_price) AS total_sales
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY sales_month;


-- Query 3: Customers with more than three orders (HAVING)
SELECT c.customer_name,
       COUNT(o.order_id) AS order_count
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
GROUP BY c.customer_id, c.customer_name
HAVING COUNT(o.order_id) > 3;


-- Query 4: Average basket value per city
SELECT c.city,
       ROUND(AVG(t.basket_value), 2) AS avg_basket_value
FROM (
    SELECT order_id, SUM(quantity * unit_price) AS basket_value
    FROM order_items
    GROUP BY order_id
) t
JOIN orders o ON o.order_id = t.order_id
JOIN customers c ON c.customer_id = o.customer_id
GROUP BY c.city;


-- Query 5: Orders without payment (LEFT JOIN)
SELECT o.order_id, o.order_date
FROM orders o
LEFT JOIN payments pay ON pay.order_id = o.order_id
WHERE pay.payment_id IS NULL;


-- Query 6: Customers with no orders
SELECT c.customer_id, c.customer_name
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL;


-- Query 7: Product-category revenue share
SELECT p.category,
       SUM(oi.quantity * oi.unit_price) AS category_revenue,
       ROUND(SUM(oi.quantity * oi.unit_price) * 100 /
            (SELECT SUM(quantity * unit_price) FROM order_items), 2) AS revenue_share_pct
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
GROUP BY p.category;


-- Query 8: Day with the highest sales
SELECT o.order_date,
       SUM(oi.quantity * oi.unit_price) AS day_sales
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY o.order_date
ORDER BY day_sales DESC
LIMIT 1;


-- Task 2: String, date and mathematical functions for customer-friendly output
SELECT CONCAT(UPPER(c.customer_name), ' from ', c.city) AS customer_label,
       DATE_FORMAT(o.order_date, '%d-%b-%Y') AS order_date_formatted,
       DATEDIFF(CURDATE(), o.order_date) AS days_since_order,
       ROUND(SUM(oi.quantity * oi.unit_price) * 1.18, 2) AS total_with_tax
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY o.order_id, c.customer_name, c.city, o.order_date;


-- Task 3: NULL behaviour in COUNT(*), COUNT(column), SUM and AVG
-- COUNT(*) counts all rows including NULLs
-- COUNT(discount) counts only non-NULL values
-- SUM and AVG ignore NULLs, so AVG = SUM / COUNT(discount), not SUM / COUNT(*)
SELECT COUNT(*) AS total_rows,
       COUNT(discount) AS non_null_discounts,
       SUM(discount) AS sum_discount,
       AVG(discount) AS avg_discount
FROM orders;


-- Task 4: Difference between WHERE and HAVING
-- WHERE filters individual rows BEFORE grouping (cannot use aggregate functions)
-- HAVING filters groups AFTER aggregation (can use aggregate functions)
-- Here WHERE keeps only orders from Feb 2026 onwards, then HAVING keeps customers whose total spend is above 500
SELECT c.customer_name,
       SUM(oi.quantity * oi.unit_price) AS total_spend
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_date >= '2026-02-01'
GROUP BY c.customer_id, c.customer_name
HAVING SUM(oi.quantity * oi.unit_price) > 500;