CREATE DATABASE IF NOT EXISTS logistics_db;
USE logistics_db;

DROP TABLE IF EXISTS shipments;
DROP TABLE IF EXISTS employees;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS carriers;
DROP TABLE IF EXISTS hubs;

CREATE TABLE hubs (
    hub_id INT PRIMARY KEY,
    hub_name VARCHAR(50),
    city VARCHAR(50)
);

CREATE TABLE carriers (
    carrier_id INT PRIMARY KEY,
    carrier_name VARCHAR(50)
);

CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    customer_name VARCHAR(50)
);

CREATE TABLE employees (
    emp_id INT PRIMARY KEY,
    emp_name VARCHAR(50),
    supervisor_id INT NULL,
    hub_id INT,
    FOREIGN KEY (supervisor_id) REFERENCES employees(emp_id),
    FOREIGN KEY (hub_id) REFERENCES hubs(hub_id)
);

CREATE TABLE shipments (
    shipment_id INT PRIMARY KEY,
    customer_id INT,
    carrier_id INT,
    origin_hub_id INT,
    dest_hub_id INT,
    ship_date DATE,
    promised_date DATE,
    delivered_date DATE,
    cost DECIMAL(10,2),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (carrier_id) REFERENCES carriers(carrier_id),
    FOREIGN KEY (origin_hub_id) REFERENCES hubs(hub_id),
    FOREIGN KEY (dest_hub_id) REFERENCES hubs(hub_id)
);

INSERT INTO hubs VALUES
(1,'Chennai Hub','Chennai'),
(2,'Mumbai Hub','Mumbai'),
(3,'Delhi Hub','Delhi'),
(4,'Kolkata Hub','Kolkata');

INSERT INTO carriers VALUES
(1,'FastTrack'),
(2,'BlueWing'),
(3,'RoadKing'),
(4,'SkyLine');

INSERT INTO customers VALUES
(1,'Arun Traders'),
(2,'Bala Exports'),
(3,'Charan Mart'),
(4,'Divya Stores');

INSERT INTO employees VALUES
(1,'Ravi',NULL,1),
(2,'Sita',1,1),
(3,'Mani',1,2),
(4,'Latha',2,3);

INSERT INTO shipments VALUES
(1,1,1,1,2,'2026-01-01','2026-01-05','2026-01-09',500),
(2,1,2,1,3,'2026-01-02','2026-01-06','2026-01-07',700),
(3,1,1,2,4,'2026-01-03','2026-01-08','2026-01-08',900),
(4,1,3,3,1,'2026-01-04','2026-01-09','2026-01-12',600),
(5,2,2,1,3,'2026-01-05','2026-01-10','2026-01-10',800),
(6,2,1,2,1,'2026-01-06','2026-01-11','2026-01-13',1000),
(7,3,3,3,2,'2026-01-07','2026-01-10','2026-01-15',400),
(8,3,2,2,2,'2026-01-08','2026-01-12','2026-01-12',650),
(9,4,1,3,3,'2026-01-09','2026-01-14','2026-01-15',300),
(10,2,3,1,2,'2026-01-10','2026-01-15','2026-01-16',750);


-- Q1: Shipments delayed by more than two days with carrier names (INNER JOIN)
SELECT s.shipment_id,
       ca.carrier_name,
       DATEDIFF(s.delivered_date, s.promised_date) AS delay_days
FROM shipments s
INNER JOIN carriers ca ON ca.carrier_id = s.carrier_id
WHERE DATEDIFF(s.delivered_date, s.promised_date) > 2;


-- Q2: Hubs with no outbound shipments (LEFT JOIN)
SELECT h.hub_id, h.hub_name
FROM hubs h
LEFT JOIN shipments s ON s.origin_hub_id = h.hub_id
WHERE s.shipment_id IS NULL;


-- Q3: Employees with their supervisors (SELF JOIN)
SELECT e.emp_name AS employee,
       sup.emp_name AS supervisor
FROM employees e
LEFT JOIN employees sup ON sup.emp_id = e.supervisor_id;


-- Q4: All carriers with number of shipments handled, including carriers with none (LEFT JOIN)
SELECT ca.carrier_name,
       COUNT(s.shipment_id) AS shipment_count
FROM carriers ca
LEFT JOIN shipments s ON s.carrier_id = ca.carrier_id
GROUP BY ca.carrier_id, ca.carrier_name;


-- Q5: All hubs with number of shipments received, including hubs that received none (RIGHT JOIN)
SELECT h.hub_name,
       COUNT(s.shipment_id) AS inbound_shipments
FROM shipments s
RIGHT JOIN hubs h ON s.dest_hub_id = h.hub_id
GROUP BY h.hub_id, h.hub_name;


-- Q6: Shipment details with customer, origin hub and destination hub names (multiple INNER JOINs)
SELECT s.shipment_id,
       c.customer_name,
       oh.hub_name AS origin_hub,
       dh.hub_name AS destination_hub,
       s.cost
FROM shipments s
INNER JOIN customers c ON c.customer_id = s.customer_id
INNER JOIN hubs oh ON oh.hub_id = s.origin_hub_id
INNER JOIN hubs dh ON dh.hub_id = s.dest_hub_id;


-- Q7: Customers who shipped to every hub (NOT EXISTS)
SELECT c.customer_name
FROM customers c
WHERE NOT EXISTS (
    SELECT 1
    FROM hubs h
    WHERE NOT EXISTS (
        SELECT 1
        FROM shipments s
        WHERE s.customer_id = c.customer_id
          AND s.dest_hub_id = h.hub_id
    )
);


-- Q8: Carriers whose average delay is above the overall average delay (subquery)
SELECT ca.carrier_name,
       ROUND(AVG(DATEDIFF(s.delivered_date, s.promised_date)), 2) AS avg_delay
FROM carriers ca
INNER JOIN shipments s ON s.carrier_id = ca.carrier_id
GROUP BY ca.carrier_id, ca.carrier_name
HAVING AVG(DATEDIFF(s.delivered_date, s.promised_date)) >
       (SELECT AVG(DATEDIFF(delivered_date, promised_date)) FROM shipments);


-- Q9: Customers who used the carrier FastTrack (IN)
SELECT customer_name
FROM customers
WHERE customer_id IN (
    SELECT s.customer_id
    FROM shipments s
    INNER JOIN carriers ca ON ca.carrier_id = s.carrier_id
    WHERE ca.carrier_name = 'FastTrack'
);


-- Q10: Customers having at least one delayed shipment (EXISTS)
SELECT c.customer_name
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM shipments s
    WHERE s.customer_id = c.customer_id
      AND s.delivered_date > s.promised_date
);


-- Task 2 (ANY): Shipments costing more than ANY shipment of customer 3
SELECT shipment_id, cost
FROM shipments
WHERE cost > ANY (SELECT cost FROM shipments WHERE customer_id = 3);


-- Task 2 (ALL): Shipments costing more than ALL shipments of customer 3
SELECT shipment_id, cost
FROM shipments
WHERE cost > ALL (SELECT cost FROM shipments WHERE customer_id = 3);


-- Task 3: Rewrite two subqueries as joins
-- Q9 rewritten as JOIN (IN -> JOIN with DISTINCT)
SELECT DISTINCT c.customer_name
FROM customers c
INNER JOIN shipments s ON s.customer_id = c.customer_id
INNER JOIN carriers ca ON ca.carrier_id = s.carrier_id
WHERE ca.carrier_name = 'FastTrack';

-- Q10 rewritten as JOIN (EXISTS -> JOIN with DISTINCT)
SELECT DISTINCT c.customer_name
FROM customers c
INNER JOIN shipments s ON s.customer_id = c.customer_id
WHERE s.delivered_date > s.promised_date;

-- Explanation:
-- Readability: the subquery form (IN / EXISTS) is more readable for pure existence checks because it avoids DISTINCT and states the intent directly.
-- The join form is more readable when columns from both tables are needed in the output.
-- Speed: on this small data both forms return identical results with no measurable difference.
-- MySQL 8.4 optimizer converts IN / EXISTS subqueries into semi-joins, so performance is usually the same.
-- The join form with DISTINCT can be slightly slower on large data because of the extra de-duplication step.


-- Task 4: Nested subquery returning the second-highest shipping cost per hub (by origin hub)
SELECT h.hub_name,
       s.cost AS second_highest_cost
FROM shipments s
INNER JOIN hubs h ON h.hub_id = s.origin_hub_id
WHERE s.cost = (
    SELECT MAX(s2.cost)
    FROM shipments s2
    WHERE s2.origin_hub_id = s.origin_hub_id
      AND s2.cost < (
          SELECT MAX(s3.cost)
          FROM shipments s3
          WHERE s3.origin_hub_id = s.origin_hub_id
      )
)
GROUP BY h.hub_name, s.cost;


-- Task 5: Join-choice table
-- Q1  | INNER JOIN       | Only shipments that have a matching carrier are needed
-- Q2  | LEFT JOIN        | Keep all hubs, then filter those with no matching shipment (NULL)
-- Q3  | SELF LEFT JOIN   | Employee and supervisor are in the same table; LEFT keeps the top employee with no supervisor
-- Q4  | LEFT JOIN        | Keep all carriers, including those with zero shipments
-- Q5  | RIGHT JOIN       | Keep all hubs (right table) even when no shipment was received
-- Q6  | INNER JOINs      | Every shipment has a customer and two hubs, so only matching rows are needed; hubs joined twice with different aliases
-- Q7  | NOT EXISTS       | Division problem: no hub exists that the customer has not shipped to
-- Q8  | INNER JOIN + HAVING subquery | Only carriers with shipments have an average; compare against overall average
-- Q9  | IN               | Checks membership in the list of FastTrack customers
-- Q10 | EXISTS           | Only checks whether at least one delayed shipment exists