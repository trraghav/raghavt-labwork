# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""GraphRAG: the LLM writes down what is connected to what; Apache AGE saves the links and follows them."""
import json
import re
from lib import ask, connect, question_to_numbers, to_numbers

db = connect()
db.execute("create extension if not exists age")
db.execute("load 'age'")
db.execute("""set search_path = ag_catalog, "$user", public""")


def cypher(query, columns):
    """Run a graph query in Cypher, the language of Apache AGE."""
    names = ", ".join(f"{name} agtype" for name in columns)
    rows = db.execute(f"select {', '.join(f'{name}::text' for name in columns)} from cypher('shop', $${query}$$) as ({names})")
    return rows.fetchall()


print("step one, before anyone asks: the LLM reads each note and writes one link")
if db.execute("select 1 from ag_graph where name = 'shop'").fetchone():
    db.execute("select drop_graph('shop', true)")
db.execute("select create_graph('shop')")
for (note,) in db.execute("select body from public.notes order by id").fetchall():
    text = ask('Turn the sentence into one JSON object with the keys src, rel, dst. rel is "makes" or "used in". '
               'Write src and dst in lower case, without "the". For "makes", src is the supplier and dst is the part. '
               'For "used in", src is the part and dst is the product. Only JSON. Sentence: ' + note)
    link = json.loads(re.search(r"\{[^}]*\}", text)[0])
    label = {"makes": "MAKES", "used in": "USED_IN"}[link["rel"]]
    src, dst = json.dumps(link["src"]), json.dumps(link["dst"])
    cypher(f"MERGE (a:Thing {{name: {src}}}) MERGE (b:Thing {{name: {dst}}}) MERGE (a)-[:{label}]->(b)", ["done"])
    print(f"  {note:34} -> ({link['src']}) -[{link['rel']}]-> ({link['dst']})")

question = "What if Supplier A closes? Which machines are affected?"
print("step two, the question:", question)
names = [name for (name,) in cypher("MATCH (n:Thing) RETURN n.name", ["name"])]
start = db.execute("""
    select name from unnest(%s::text[], %s::vector[]) t (name, numbers)
    order by numbers <=> %s::vector limit 1""",
    (names, [str(n) for n in to_numbers(names)], question_to_numbers(question))).fetchone()[0]
print("  the name closest to the question:", start)
rows = cypher(f"""MATCH path = (s:Thing {{name: {json.dumps(start)}}})-[*1..5]->(x)
                  UNWIND relationships(path) AS r WITH DISTINCT r
                  RETURN startNode(r).name, type(r), endNode(r).name, id(r) ORDER BY id(r)""", ["src", "rel", "dst", "id"])
facts = ". ".join(f"{src} {rel.lower().replace('_', ' ')} {dst}" for src, rel, dst, _ in rows)
print("  the links from there:", facts)
answer = ask(f"Using only these facts, answer in one short sentence. Facts: {facts}. Question: {question}")
print("  answer:", answer)
print("::result open_graph=" + answer)
