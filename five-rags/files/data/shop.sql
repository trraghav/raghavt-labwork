-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The coffee machine shop. Both databases get exactly these rows. All of it is invented.

-- The manual is one text, one sentence group per line.
create table manual (id int primary key, body text not null);
insert into manual values (1,
'For a stronger cup, use a finer grind.
Fill the water tank before the first use.
Clean the milk nozzle after every use.
Set the timer to start brewing in the morning.
Error E1: the machine is too hot. Let it cool down.
Error E4: the water tank is empty. Fill it up.
Error E7: the bean container is empty. Add beans.
Error E9: the drip tray is full. Empty it.');

-- Notes about suppliers. No note answers "what if Supplier A closes?" alone.
create table notes (id int primary key, body text not null);
insert into notes values
  (1, 'Supplier A makes the pump.'),
  (2, 'The pump is used in the Mini.'),
  (3, 'The pump is used in the Pro.'),
  (4, 'Supplier B makes the grinder.'),
  (5, 'The grinder is used in the Max.');

create table rules (id int primary key, body text not null);
insert into rules values
  (1, 'Leaks: empty the water tank, then switch the machine off.'),
  (2, 'Warranty: repairs are free for 2 years from the day you bought the machine. Leaks are covered.'),
  (3, 'Returns: send an item back within 30 days.'),
  (4, 'Delivery takes two to four days.');

-- Anna always bought her machine 9 months ago, whatever day you run this.
create table orders (id int primary key, customer text not null, item text not null, bought date not null);
insert into orders values
  (1, 'Anna', 'Mini coffee machine', current_date - interval '9 months 16 days'),
  (2, 'Ben',  'Pro coffee machine',  current_date - interval '3 years 7 months');

-- The pictures of the manual. The text next to a light says what it means.
create table pictures (id int primary key, name text not null, meaning text, picture bytea not null);
insert into pictures
select id, name, meaning, pg_read_binary_file('/lab/data/pictures/' || name)
from (values
  (1, 'espresso-machine.jpg', null),
  (2, 'kettle.jpg',           null),
  (3, 'milk-jug.jpg',         null),
  (4, 'beans.jpg',            null),
  (5, 'light-red.png',        'Red light: time to clean the machine.'),
  (6, 'light-blue.png',       'Blue light: the machine is heating up.'),
  (7, 'light-green.png',      'Green light: ready to brew.')) p (id, name, meaning);
