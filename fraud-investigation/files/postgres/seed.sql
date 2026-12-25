-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- An invented bank: 20,000 customers with one card each, and 3 million payments over three years.
create extension pgaa cascade;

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
-- The card of the story lives in Mumbai.
update customers set name = 'Asha', home_city = 'Mumbai' where card_id = 1001;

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

-- Where the copy goes. It is empty until step 1.
select pgfs.create_storage_location('lake', 's3://lake',
  '{"endpoint": "http://lake:9000", "allow_http": "true", "aws_region": "us-east-1",
    "aws_access_key_id": "demo", "aws_secret_access_key": "demodemo"}') \g /dev/null

vacuum analyze payments;
analyze customers;

create schema lab;
create table lab.seed as select now() as finished;
