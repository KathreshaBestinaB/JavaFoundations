
create database if not exists telecom_db;
use telecom_db;

drop procedure if exists sp_recharge_safe;
drop procedure if exists sp_recharge;
drop procedure if exists sp_notify_cursor;
drop function if exists fn_validity_days_left;
drop view if exists vw_recharge_summary;
drop view if exists vw_prepaid_subscribers;
drop table if exists notifications;
drop table if exists recharge_history;
drop table if exists subscribers;
drop table if exists plans;

create table plans (
    plan_id int primary key,
    plan_name varchar(50),
    price decimal(10,2),
    validity_days int
);

create table subscribers (
    subscriber_id int primary key,
    name varchar(50),
    phone varchar(15),
    subscriber_type varchar(10),
    balance decimal(10,2),
    plan_id int,
    plan_expiry date,
    aadhaar_no varchar(12),
    email varchar(80),
    foreign key (plan_id) references plans(plan_id)
);

create table recharge_history (
    recharge_id int auto_increment primary key,
    subscriber_id int,
    plan_id int,
    amount decimal(10,2),
    recharge_date date,
    foreign key (subscriber_id) references subscribers(subscriber_id),
    foreign key (plan_id) references plans(plan_id)
);

create table notifications (
    notification_id int auto_increment primary key,
    subscriber_id int,
    message varchar(200),
    created_at timestamp default current_timestamp
);

insert into plans values
(1,'Basic',100,28),
(2,'Standard',250,56),
(3,'Premium',500,84);

insert into subscribers values
(1,'Arun','9000000001','PREPAID',20,1,date_add(curdate(), interval 5 day),'111122223333','arun@mail.com'),
(2,'Bala','9000000002','PREPAID',45,2,date_add(curdate(), interval 30 day),'222233334444','bala@mail.com'),
(3,'Charan','9000000003','PREPAID',120,3,date_add(curdate(), interval 60 day),'333344445555','charan@mail.com'),
(4,'Divya','9000000004','POSTPAID',10,2,date_add(curdate(), interval 10 day),'444455556666','divya@mail.com'),
(5,'Esha','9000000005','PREPAID',30,1,date_sub(curdate(), interval 2 day),'555566667777','esha@mail.com'),
(6,'Farhan','9000000006','PREPAID',75,2,date_add(curdate(), interval 15 day),'666677778888','farhan@mail.com');

insert into recharge_history (subscriber_id, plan_id, amount, recharge_date) values
(1,1,100,'2026-01-05'),
(2,2,250,'2026-01-10'),
(3,3,500,'2026-02-01'),
(5,1,100,'2026-02-15'),
(6,2,250,'2026-03-01'),
(3,1,100,'2026-03-05');


-- task 1: create views

create view vw_prepaid_subscribers as
select subscriber_id, name, phone, balance, plan_id, plan_expiry
from subscribers
where subscriber_type = 'PREPAID';

create view vw_recharge_summary as
select s.subscriber_id,
       s.name,
       count(r.recharge_id) as recharge_count,
       coalesce(sum(r.amount), 0) as total_recharged,
       max(r.recharge_date) as last_recharge_date
from vw_prepaid_subscribers s
left join recharge_history r on r.subscriber_id = s.subscriber_id
group by s.subscriber_id, s.name;

select * from vw_prepaid_subscribers;
select * from vw_recharge_summary;


-- task 2: sp_recharge

delimiter $$

create procedure sp_recharge(
    in p_subscriber_id int,
    in p_plan_id int,
    in p_amount decimal(10,2),
    out p_new_balance decimal(10,2)
)
begin
    declare v_price decimal(10,2);
    declare v_validity int;
    declare v_type varchar(10);

    declare exit handler for sqlexception
    begin
        rollback;
        resignal;
    end;

    start transaction;

    if p_amount is null or p_amount <= 0 then
        signal sqlstate '45000' set message_text = 'Recharge amount must be greater than zero';
    end if;

    select price, validity_days into v_price, v_validity
    from plans
    where plan_id = p_plan_id;

    if v_price is null then
        signal sqlstate '45000' set message_text = 'Invalid plan';
    end if;

    select subscriber_type into v_type
    from subscribers
    where subscriber_id = p_subscriber_id
    for update;

    if v_type is null or v_type <> 'PREPAID' then
        signal sqlstate '45000' set message_text = 'Subscriber not found or not a prepaid subscriber';
    end if;

    if p_amount < v_price then
        signal sqlstate '45000' set message_text = 'Amount is less than the plan price';
    end if;

    update subscribers
    set balance = balance + p_amount,
        plan_id = p_plan_id,
        plan_expiry = date_add(greatest(plan_expiry, curdate()), interval v_validity day)
    where subscriber_id = p_subscriber_id;

    insert into recharge_history (subscriber_id, plan_id, amount, recharge_date)
    values (p_subscriber_id, p_plan_id, p_amount, curdate());

    select balance into p_new_balance
    from subscribers
    where subscriber_id = p_subscriber_id;

    commit;
end$$

delimiter ;

call sp_recharge(3, 1, 100, @new_balance);
select @new_balance as new_balance_after_recharge;


-- task 3: function to calculate validity days left

delimiter $$

create function fn_validity_days_left(p_subscriber_id int)
returns int
reads sql data
begin
    declare v_expiry date;

    select plan_expiry into v_expiry
    from subscribers
    where subscriber_id = p_subscriber_id;

    return greatest(datediff(v_expiry, curdate()), 0);
end$$

delimiter ;

select subscriber_id,
       name,
       plan_expiry,
       fn_validity_days_left(subscriber_id) as validity_days_left
from vw_prepaid_subscribers;


-- task 4: cursor with not found handler

delimiter $$

create procedure sp_notify_cursor()
begin
    declare v_done int default 0;
    declare v_id int;
    declare v_balance decimal(10,2);

    declare cur_low cursor for
        select subscriber_id, balance
        from vw_prepaid_subscribers
        where balance < 50;

    declare continue handler for not found set v_done = 1;

    open cur_low;

    read_loop: loop
        fetch cur_low into v_id, v_balance;

        if v_done = 1 then
            leave read_loop;
        end if;

        insert into notifications (subscriber_id, message)
        values (v_id, concat('Low balance alert: ', v_balance, ' units remaining'));
    end loop;

    close cur_low;
end$$

delimiter ;


-- cursor version with timing

truncate table notifications;

set @start_time = now(6);

call sp_notify_cursor();

select timestampdiff(microsecond, @start_time, now(6)) as cursor_time_microseconds;

select * from notifications;


-- set-based version with timing

truncate table notifications;

set @start_time = now(6);

insert into notifications (subscriber_id, message)
select subscriber_id, concat('Low balance alert: ', balance, ' units remaining')
from vw_prepaid_subscribers
where balance < 50;

select timestampdiff(microsecond, @start_time, now(6)) as set_based_time_microseconds;

select * from notifications;


-- task 5: error handling using handler and signal

delimiter $$

create procedure sp_recharge_safe(
    in p_subscriber_id int,
    in p_plan_id int,
    in p_amount decimal(10,2)
)
begin
    declare v_msg varchar(255);
    declare v_balance decimal(10,2);

    declare exit handler for sqlexception
    begin
        get diagnostics condition 1 v_msg = message_text;
        select concat('Error handled: ', v_msg) as result;
    end;

    call sp_recharge(p_subscriber_id, p_plan_id, p_amount, v_balance);

    select concat('Recharge successful, new balance ', v_balance) as result;
end$$

delimiter ;

call sp_recharge_safe(1, 2, -50);

call sp_recharge_safe(1, 99, 250);

call sp_recharge_safe(2, 2, 250);

call sp_recharge(1, 2, -50, @new_balance);
