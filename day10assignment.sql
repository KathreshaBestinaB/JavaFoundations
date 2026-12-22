
create database if not exists retail_price_db;
use retail_price_db;

drop procedure if exists sp_test_single_row_invalid;
drop procedure if exists sp_test_multi_row_invalid;
drop trigger if exists trg_price_before_update;
drop trigger if exists trg_price_after_update;
drop table if exists price_audit;
drop table if exists product_price;

create table product_price (
    product_id int primary key,
    product_name varchar(50),
    cost decimal(10,2),
    price decimal(10,2)
) engine=innodb;

create table price_audit (
    audit_id int auto_increment primary key,
    product_id int,
    old_price decimal(10,2),
    new_price decimal(10,2),
    changed_by varchar(100),
    changed_at datetime
) engine=innodb;

insert into product_price values
(1,'laptop',40000,50000),
(2,'phone',15000,20000),
(3,'mouse',150,300),
(4,'keyboard',400,700);


-- task 1: after update trigger on product_price recording old price, new price, user and time into price_audit using old and new

delimiter $$

create trigger trg_price_after_update
after update on product_price
for each row
begin
    if old.price <> new.price then
        insert into price_audit (product_id, old_price, new_price, changed_by, changed_at)
        values (old.product_id, old.price, new.price, user(), now());
    end if;
end$$

delimiter ;


-- task 2: before update trigger rejecting any price below cost using signal sqlstate '45000'

delimiter $$

create trigger trg_price_before_update
before update on product_price
for each row
begin
    if new.price < new.cost then
        signal sqlstate '45000'
        set message_text = 'price cannot be below cost price';
    end if;
end$$

delimiter ;


-- task 3: test with single-row and multi-row updates and record the evidence

select * from product_price;


-- test 1: valid single-row update (expect 1 audit row)

update product_price
set price = 55000
where product_id = 1;

select * from price_audit;


-- test 2: invalid single-row update, price below cost (expect rejection and no change)

delimiter $$

create procedure sp_test_single_row_invalid()
begin
    declare v_msg varchar(255);

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1 v_msg = message_text;
        select concat('rejected: ', v_msg) as result;
    end;

    update product_price
    set price = 100
    where product_id = 3;

    select 'update succeeded' as result;
end$$

delimiter ;

call sp_test_single_row_invalid();

select * from product_price
where product_id = 3;


-- test 3: valid multi-row update (expect 4 new audit rows, one per affected row)

update product_price
set price = price + 100
where product_id > 0;

select * from product_price;

select * from price_audit;


-- test 4: multi-row update where some rows violate the rule (expect whole statement rejected, no price changed, no new audit rows)

delimiter $$

create procedure sp_test_multi_row_invalid()
begin
    declare v_msg varchar(255);

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1 v_msg = message_text;
        select concat('rejected: ', v_msg) as result;
    end;

    update product_price
    set price = price - 500
    where product_id > 0;

    select 'update succeeded' as result;
end$$

delimiter ;

call sp_test_multi_row_invalid();

select * from product_price;

select count(*) as audit_rows_total
from price_audit;


-- explanation: mysql triggers are row-level (for each row only; there is no statement-level trigger)
-- the trigger body runs once for every row touched by the statement
-- evidence: the single update in test 3 changed four rows and created four audit rows
-- in test 4 the trigger rejected the first row that violated the rule; because innodb treats a statement as atomic, every row changed earlier by that same statement was rolled back
-- the audit rows written by the after update trigger for those rows were also rolled back, so prices and the audit table stay consistent


-- task 4: two risks of triggers and a case where application code is better

-- risk 1 - hidden logic: the trigger runs silently on every update, so a developer reading the application code or the sql statement cannot see the price check or the audit write, which makes debugging and maintenance harder

-- risk 2 - cascading effects: a trigger that writes to another table can fire further triggers on that table, and a slow or failing trigger slows down or fails the original update, which can cause unexpected locks and performance problems on bulk updates

-- application code is better for: sending an email or sms, or calling an external service, when a price changes

-- triggers run inside the database transaction and cannot safely call external systems, and a slow call would hold row locks and block other users

-- the application can perform that work after the transaction commits, with retries and proper error handling


-- task 5: list the triggers in the schema from information_schema

select trigger_name,
       event_manipulation,
       event_object_table,
       action_timing,
       action_statement
from information_schema.triggers
where trigger_schema = database()
order by event_object_table, action_timing;
