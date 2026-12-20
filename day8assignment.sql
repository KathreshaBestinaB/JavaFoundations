CREATE DATABASE IF NOT EXISTS inventory_db;
USE inventory_db;

DROP PROCEDURE IF EXISTS place_order;
DROP TABLE IF EXISTS order_lines;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS stock_myisam;
DROP TABLE IF EXISTS stock_innodb;

CREATE TABLE products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(50),
    category VARCHAR(50),
    stock INT,
    price DECIMAL(10,2)
) ENGINE=InnoDB;

CREATE TABLE orders (
    order_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_name VARCHAR(50),
    order_date DATE
) ENGINE=InnoDB;

CREATE TABLE order_lines (
    line_id INT AUTO_INCREMENT PRIMARY KEY,
    order_id INT,
    product_id INT,
    quantity INT,
    unit_price DECIMAL(10,2),
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
) ENGINE=InnoDB;

INSERT INTO products VALUES
(1,'Laptop','Electronics',10,50000),
(2,'Phone','Electronics',25,20000),
(3,'Tablet','Electronics',5,15000),
(4,'Headset','Electronics',40,2000),
(5,'Novel','Books',100,300),
(6,'Textbook','Books',8,800),
(7,'Comics','Books',60,150),
(8,'Atlas','Books',4,600);

INSERT INTO orders (customer_name, order_date) VALUES
('Arun','2026-01-10'),
('Bala','2026-01-15'),
('Charan','2026-01-20'),
('Divya','2026-02-05'),
('Esha','2026-02-12'),
('Farhan','2026-02-20'),
('Arun','2026-03-03'),
('Bala','2026-03-10'),
('Charan','2026-03-18');

INSERT INTO order_lines (order_id, product_id, quantity, unit_price) VALUES
(1,1,1,50000),(1,5,3,300),
(2,2,2,20000),(2,6,1,800),
(3,4,5,2000),(3,7,4,150),
(4,1,2,50000),(4,5,2,300),
(5,2,1,20000),(5,3,1,15000),(5,7,6,150),
(6,4,3,2000),(6,6,2,800),(6,8,1,600),
(7,1,1,50000),(7,5,5,300),
(8,2,3,20000),(8,3,2,15000),(8,7,2,150),
(9,4,4,2000),(9,6,1,800),(9,8,2,600);


-- Task 1: Transaction that decrements stock, inserts the order and the order lines, and rolls back when stock is insufficient
DELIMITER $$
CREATE PROCEDURE place_order(
    IN p_customer VARCHAR(50),
    IN p_product_id INT,
    IN p_qty INT,
    IN p_order_date DATE
)
BEGIN
    DECLARE v_stock INT;
    DECLARE v_price DECIMAL(10,2);
    DECLARE v_order_id INT;

    START TRANSACTION;

    UPDATE products SET stock = stock - p_qty WHERE product_id = p_product_id;

    SELECT stock, price INTO v_stock, v_price
    FROM products
    WHERE product_id = p_product_id;

    IF v_stock < 0 THEN
        ROLLBACK;
        SELECT 'Insufficient stock - transaction rolled back' AS result;
    ELSE
        INSERT INTO orders (customer_name, order_date) VALUES (p_customer, p_order_date);
        SET v_order_id = LAST_INSERT_ID();
        INSERT INTO order_lines (order_id, product_id, quantity, unit_price)
        VALUES (v_order_id, p_product_id, p_qty, v_price);
        COMMIT;
        SELECT 'Order placed - transaction committed' AS result;
    END IF;
END$$
DELIMITER ;

-- Task 1 (proof): stock and order count before
SELECT stock AS tablet_stock_before FROM products WHERE product_id = 3;
SELECT COUNT(*) AS orders_before FROM orders;

-- Successful order: 2 tablets (stock 5 -> 3)
CALL place_order('Gopal', 3, 2, '2026-04-10');
SELECT stock AS tablet_stock_after_success FROM products WHERE product_id = 3;

-- Failed order: 10 tablets (only 3 left) - rollback expected, stock stays 3, no new order
CALL place_order('Hari', 3, 10, '2026-04-10');
SELECT stock AS tablet_stock_after_rollback FROM products WHERE product_id = 3;
SELECT COUNT(*) AS orders_after FROM orders;


-- Task 2: Correlated subquery - products whose stock is below the average for their category
SELECT p.product_name, p.category, p.stock
FROM products p
WHERE p.stock < (
    SELECT AVG(p2.stock)
    FROM products p2
    WHERE p2.category = p.category
);


-- Task 3: CTE report ranking products by sales within each category (ROW_NUMBER + PARTITION BY), top three only
WITH product_sales AS (
    SELECT p.product_id,
           p.product_name,
           p.category,
           SUM(ol.quantity * ol.unit_price) AS total_sales
    FROM products p
    JOIN order_lines ol ON ol.product_id = p.product_id
    GROUP BY p.product_id, p.product_name, p.category
),
ranked AS (
    SELECT product_name,
           category,
           total_sales,
           ROW_NUMBER() OVER (PARTITION BY category ORDER BY total_sales DESC) AS rank_in_category
    FROM product_sales
)
SELECT category, product_name, total_sales, rank_in_category
FROM ranked
WHERE rank_in_category <= 3
ORDER BY category, rank_in_category;


-- Task 4: LEAD and LAG - month-on-month change in sales for each product
WITH monthly AS (
    SELECT p.product_name,
           DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
           SUM(ol.quantity * ol.unit_price) AS monthly_sales
    FROM products p
    JOIN order_lines ol ON ol.product_id = p.product_id
    JOIN orders o ON o.order_id = ol.order_id
    GROUP BY p.product_id, p.product_name, DATE_FORMAT(o.order_date, '%Y-%m')
)
SELECT product_name,
       sales_month,
       monthly_sales,
       LAG(monthly_sales) OVER (PARTITION BY product_name ORDER BY sales_month) AS previous_month_sales,
       monthly_sales - LAG(monthly_sales) OVER (PARTITION BY product_name ORDER BY sales_month) AS month_on_month_change,
       LEAD(monthly_sales) OVER (PARTITION BY product_name ORDER BY sales_month) AS next_month_sales
FROM monthly
ORDER BY product_name, sales_month;


-- Task 5: ACID explained with one example each from this scenario
-- Atomicity: stock decrement, order insert and order-line insert succeed together or not at all. If stock is insufficient, ROLLBACK undoes the decrement (shown in Task 1).
-- Consistency: stock never stays negative and every order line belongs to an existing order and product (foreign keys), so the database moves from one valid state to another.
-- Isolation: two customers buying the last unit at the same time cannot both succeed; InnoDB row locks make the second transaction wait for the first to finish.
-- Durability: once COMMIT returns for an order, the order and the reduced stock survive a server crash or restart (InnoDB redo log).

-- Task 5 (non-transactional design breaking atomicity): MyISAM ignores ROLLBACK, InnoDB honours it
CREATE TABLE stock_myisam (product_id INT PRIMARY KEY, stock INT) ENGINE=MyISAM;
CREATE TABLE stock_innodb (product_id INT PRIMARY KEY, stock INT) ENGINE=InnoDB;
INSERT INTO stock_myisam VALUES (1, 10);
INSERT INTO stock_innodb VALUES (1, 10);

START TRANSACTION;
UPDATE stock_myisam SET stock = stock - 5 WHERE product_id = 1;
UPDATE stock_innodb SET stock = stock - 5 WHERE product_id = 1;
ROLLBACK;

-- MyISAM stays at 5 (rollback had no effect = stock lost), InnoDB returns to 10
SELECT 'MyISAM' AS engine, stock FROM stock_myisam
UNION ALL
SELECT 'InnoDB', stock FROM stock_innodb;