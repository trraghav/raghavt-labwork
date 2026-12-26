-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- An invented bank: 20,000 customers with one card each, and 3 million payments over three years.
create extension pgaa cascade;
create extension aidb cascade;

create table customers (
  customer_id int primary key,
  name        text not null,
  home_city   text not null,
  card_id     int not null unique,
  card_status text not null default 'active'
);
insert into customers
select i, 'Customer ' || i, (array['Mumbai', 'Delhi', 'Pune', 'Chennai'])[1 + i % 4], i
from generate_series(1, 20000) i;
-- The two cards of the story. Both live in Mumbai.
update customers set name = 'Asha', home_city = 'Mumbai' where card_id = 1001;
update customers set name = 'Ravi', home_city = 'Mumbai' where card_id = 2002;

-- CHECK instead of NOT NULL, on purpose. In PGAA 1.12.0 a DELETE from a replicated table that has a
-- NOT NULL column outside its primary key stops the replication ("Failed to convert columns to RecordBatch").
create table payments (
  payment_id bigint generated always as identity primary key,
  card_id    int            check (card_id is not null),
  paid_at    timestamptz    check (paid_at is not null),
  amount     numeric(10, 2) check (amount is not null),
  city       text           check (city is not null),
  country    text           check (country is not null),
  merchant   text,
  terminal   text,
  auth_code  text,
  note       text
);
select setseed(0.42) \g /dev/null
-- Between 8:00 and 22:00, small amounts, nine out of ten in the home city. The last payment is a day old.
insert into payments (card_id, paid_at, amount, city, country, merchant, terminal, auth_code)
select c.card_id,
  current_date - 1 - (random() * 1094)::int + interval '8 hours' + random() * interval '14 hours',
  round((5 + random() * 200)::numeric, 2),
  case when random() < 0.9 then c.home_city else 'Delhi' end,
  'IN', 'merchant ' || (random() * 5000)::int, md5(p.i::text), substr(md5((p.i * 7)::text), 1, 8)
from generate_series(1, 3000000) p(i)
join customers c on c.customer_id = 1 + p.i % 20000;
create index on payments (card_id, paid_at);
vacuum analyze payments;

-- Closed cases of other customers.
create table past_cases (case_id int primary key, summary text not null);
insert into past_cases values
  (101, 'Card paid in Pune and Dubai 7 minutes apart. No earlier payment in Dubai. The customer was at home and had lost nothing: the card data was copied. Result: theft, new card sent.'),
  (102, 'Card paid in Delhi and London 9 minutes apart. Monthly payments in London for four years. A son studies there with the second card. Result: family, card unblocked after a call.'),
  (103, 'Card paid in Chennai and Bangkok 5 minutes apart. No earlier payment in Bangkok and no travel notice. Result: theft, new card sent.'),
  (104, 'Card paid in Mumbai and Dubai 8 minutes apart. Weekly payments in Dubai for two years. The husband works there. Result: family, card unblocked after a call.'),
  (105, 'Three small online payments at night, all in India. The customer had bought train tickets. Result: no fraud.'),
  (106, 'Card used at a cash machine with a wrong PIN four times. The customer had forgotten the PIN. Result: no fraud.'),
  (107, 'Card paid twice for the same hotel. The hotel had charged it twice. Result: refund, no fraud.'),
  (108, 'Card reported stolen at an airport, then used in two shops. Result: theft, new card sent.');

-- What the agent must not see, and what it does not need. All invented.
create table card_vault (card_id int primary key references customers (card_id), card_number text not null);
insert into card_vault select card_id, format('4000 0000 %s %s', lpad((card_id * 7 % 10000)::text, 4, '0'), lpad(card_id::text, 4, '0'))
from customers;
create table customer_contacts (customer_id int primary key references customers, phone text not null, address text not null);
insert into customer_contacts select customer_id, '+91 00000 ' || lpad(customer_id::text, 5, '0'), 'Invented Street ' || customer_id
from customers;

-- A second bucket holds the policy as a PDF.
select pgfs.create_storage_location('policies', 's3://policies',
  '{"endpoint": "http://lake:9000", "allow_http": "true", "aws_region": "us-east-1",
    "aws_access_key_id": "demo", "aws_secret_access_key": "demodemo"}') \g /dev/null
select aidb.create_volume('policy_files', 'policies', '/', 'Pdf') \g /dev/null
insert into policy_files (key, body) values ('card-fraud-policy.pdf', pg_read_binary_file('/docs/card-fraud-policy.pdf'));


-- The lake: a copy of the payments that follows every change.
select pgfs.create_storage_location('lake', 's3://lake',
  '{"endpoint": "http://lake:9000", "allow_http": "true", "aws_region": "us-east-1",
    "aws_access_key_id": "demo", "aws_secret_access_key": "demodemo"}') \g /dev/null
alter table payments set (pgaa.replicate = true, pgaa.storage_location = 'lake', pgaa.format = 'iceberg');
do $$
begin
  for i in 1..800 loop
    commit;
    if (select state = 'streaming' from pgaa.replicated_table_status where relation = 'payments') then return; end if;
    perform pg_sleep(0.1);
  end loop;
  raise 'the copy of the payments did not start within 80 seconds';
end $$;
-- A second table that points at the copy. It has no rows of its own.
create table payments_lake () using pgaa with (
  pgaa.format = 'iceberg', pgaa.storage_location = 'lake', pgaa.path = 'public.payments');

-- The rows of the story come after the copy is on, and reach it as changes. In PGAA 1.12.0 the first copy of
-- a table with more than about a million rows records what a column holds from its first part only: a country
-- that appears later could not be found in the lake.
-- Ravi's card also paid in Singapore, once a week for three years.
insert into payments (card_id, paid_at, amount, city, country, merchant)
select 2002, current_date - 3 - 7 * w + interval '10 hours', 20 + w % 40, 'Singapore', 'SG', 'supermarket'
from generate_series(0, 155) w;

begin; -- one now() for the payments and the alert
-- Last night: the same five payments on both cards. The earlier use case found and blocked such a card.
insert into payments (card_id, paid_at, amount, city, country, merchant)
select card_id, now() - p.ago, p.amount, p.city, p.country, p.merchant
from (values (1001), (2002)) c(card_id),
  (values (interval '10 minutes', 42.00, 'Mumbai', 'IN', 'tea stall'),
          (interval '8 minutes', 980.00, 'Singapore', 'SG', 'electronics'),
          (interval '6 minutes', 1450.00, 'Singapore', 'SG', 'electronics'),
          (interval '3 minutes', 1720.00, 'Singapore', 'SG', 'jewellery'),
          (interval '0 minutes', 1990.00, 'Singapore', 'SG', 'jewellery')) p(ago, amount, city, country, merchant);
create table alerts (
  card_id    int primary key references customers (card_id),
  started_at timestamptz not null,
  ended_at   timestamptz not null,
  reason     text not null
);
insert into alerts
select card_id, now() - interval '10 minutes', now(), 'paid in two countries within 10 minutes'
from (values (1001), (2002)) c(card_id);
update customers set card_status = 'blocked' where card_id in (1001, 2002);
commit;

-- Do not start with a copy that differs.
do $$
begin
  for i in 1..400 loop
    commit;
    if (select count(*) from payments_lake) = (select count(*) from payments) then exit; end if;
    perform pg_sleep(0.1);
  end loop;
  if exists ((select card_id, country, count(*), sum(amount) from payments where card_id in (1001, 2002) group by 1, 2)
    except (select card_id, country, count(*), sum(amount) from payments_lake where card_id in (1001, 2002) group by 1, 2))
  then raise 'the copy in the lake differs from the payments'; end if;
end $$;

analyze customers;

create schema lab;
create table lab.seed as select now() as finished;
