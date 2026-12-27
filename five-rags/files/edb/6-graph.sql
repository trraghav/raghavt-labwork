-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- GraphRAG: the LLM writes down what is connected to what, called from SQL. Apache AGE, from EDB, saves the links and follows them.
\pset footer off
\set QUIET on
set client_min_messages = warning;
create extension if not exists age;
load 'age';
set search_path = public, ag_catalog;

\echo step one, before anyone asks: the LLM reads each note and writes one link
create temp table links as
select id, body as note, link->>'src' as src, link->>'rel' as rel, link->>'dst' as dst
from notes, lateral (select substring(aidb.generate_text('writer',
  'Turn the sentence into one JSON object with the keys src, rel, dst. rel is "makes" or "used in". '
  'Write src and dst in lower case, without "the". For "makes", src is the supplier and dst is the part. '
  'For "used in", src is the part and dst is the product. Only JSON. Sentence: ' || body) from '\{[^}]*\}')::jsonb) t (link);
select note, src, rel, dst from links order by id;

do $$
declare l record;
begin
  if exists (select from ag_graph where name = 'shop') then perform drop_graph('shop', true); end if;
  perform create_graph('shop');
  for l in select to_json(src) as src, case rel when 'makes' then 'MAKES' when 'used in' then 'USED_IN' end as rel, to_json(dst) as dst
           from links order by id loop
    execute format('select * from cypher(''shop'', $c$ MERGE (a:Thing {name: %s}) MERGE (b:Thing {name: %s}) MERGE (a)-[:%s]->(b) $c$) as (done agtype)',
                   l.src, l.dst, l.rel);
  end loop;
end $$;

\set question 'What if Supplier A closes? Which machines are affected?'
\echo step two, the question: :question
\echo find the name closest to it
select name as start from (select src from links union select dst from links) n (name)
order by aidb.encode_text('bge-small-en-v1.5-f16', name)::vector
     <=> aidb.encode_text_query('bge-small-en-v1.5-f16', :'question')::vector limit 1 \gset
\echo :start

\echo then follow the links from there, with Cypher, the language of Apache AGE
prepare follow(agtype) as
select string_agg(format('%s %s %s', src::text, lower(replace(rel::text, '_', ' ')), dst::text), '. ' order by id) as facts
from cypher('shop', $$
  MATCH path = (s:Thing {name: $start})-[*1..5]->(x)
  UNWIND relationships(path) AS r WITH DISTINCT r
  RETURN startNode(r).name, type(r), endNode(r).name, id(r)
$$, $1) as (src agtype, rel agtype, dst agtype, id agtype);
select json_build_object('start', :'start') as parameters \gset
execute follow(:'parameters') \gset
\echo :facts

\echo add and write
select aidb.generate_text('writer',
  format('Using only these facts, answer in one short sentence. Facts: %s. Question: %s', :'facts', :'question')) as answer \gset
\echo answer: :answer
\echo ::result edb_graph=:answer
