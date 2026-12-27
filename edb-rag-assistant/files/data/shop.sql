-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The coffee machine shop. All data is invented.
-- The PDFs are rows: the file itself is in a bytea column. Version 2 of the manual comes later, in step 3.
create table manuals (id int primary key, title text not null, pdf bytea not null);
insert into manuals values
  (1, 'Mini coffee machine manual', pg_read_binary_file('/lab/data/pdf/mini-manual-old.pdf')),
  (2, 'Descaling tips',             pg_read_binary_file('/lab/data/pdf/descaling-tips.pdf'));

create table rules (id int primary key, body text not null);
insert into rules values
  (1, 'Leaks: empty the water tank, then switch the machine off.'),
  (2, 'Warranty: repairs are free for 2 years from the day you bought the machine. Leaks are covered.'),
  (3, 'Returns: send an item back within 30 days.'),
  (4, 'Delivery takes two to four days.');

create table orders (id int primary key, customer text not null, item text not null, bought date not null);
insert into orders values
  (1, 'Anna', 'Mini coffee machine', current_date - interval '9 months 16 days'),
  (2, 'Ben',  'Pro coffee machine',  current_date - interval '3 years 7 months');

create table supplier_prices (id int primary key, supplier text not null, part text not null, price_eur numeric(6,2) not null);
insert into supplier_prices values (1, 'Supplier A', 'pump', 11.40), (2, 'Supplier B', 'grinder', 23.75);

-- The text next to a light says what it means. Loaded last: the container is ready when these rows are there.
create table pictures (id int primary key, name text not null, meaning text, picture bytea not null);
insert into pictures select id, name, meaning, pg_read_binary_file('/lab/data/pictures/' || name) from (values
  (1, 'espresso-machine.jpg', null), (2, 'kettle.jpg', null), (3, 'milk-jug.jpg', null), (4, 'beans.jpg', null),
  (5, 'light-red.png',   'Red light: time to clean the machine.'),
  (6, 'light-blue.png',  'Blue light: the machine is heating up.'),
  (7, 'light-green.png', 'Green light: ready to brew.')) p (id, name, meaning);
