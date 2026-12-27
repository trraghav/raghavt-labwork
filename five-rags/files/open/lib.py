# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""The parts that every program here needs: the database, and the three calls to the model server."""
import os
import httpx
import psycopg
from pgvector.psycopg import register_vector

models = httpx.Client(base_url=os.environ["MODELS_URL"], timeout=600)


def call(path, **body):
    answer = models.post(path, json=body)
    answer.raise_for_status()
    return answer.json()


def connect():
    """Host, user, password and database come from the PG... variables in compose.yaml."""
    db = psycopg.connect(autocommit=True)
    db.execute("create extension if not exists vector")
    register_vector(db)
    return db


def ask(prompt):
    """The LLM writes an answer. Temperature 0: it always takes the most likely word."""
    answer = call("/v1/chat/completions", model="writer", temperature=0, max_tokens=600,
                  messages=[{"role": "user", "content": prompt}])
    return answer["choices"][0]["message"]["content"].strip()


def to_numbers(texts):
    """The embedding model turns each text into 384 numbers."""
    return [row["embedding"] for row in call("/v1/embeddings", model="embedder", input=texts)["data"]]


def question_to_numbers(question):
    """BGE wants this sentence in front of a question, and nothing in front of a stored text."""
    return str(to_numbers(["Represent this sentence for searching relevant passages: " + question])[0])


def rerank(question, texts):
    """The reranker reads the question together with each text, and gives each pair a score."""
    rows = call("/v1/rerank", model="reranker", query=question, documents=texts)["results"]
    return sorted(((row["relevance_score"], texts[row["index"]]) for row in rows), reverse=True)


def load(db):
    """The indexing program: cut the manual into chunks, turn chunks and rules into numbers, save both."""
    db.execute("""
        drop table if exists chunks;
        create table chunks (
            id      int generated always as identity primary key,
            source  text not null,
            body    text not null,
            numbers vector(384) not null);
        create index on chunks using hnsw (numbers vector_cosine_ops);
        create index on chunks using gin (to_tsvector('simple', body));""")
    chunks = [("manual", line) for (text,) in db.execute("select body from manual") for line in text.splitlines()]
    chunks += [("rules", text) for (text,) in db.execute("select body from rules order by id")]
    for (source, body), numbers in zip(chunks, to_numbers([body for _, body in chunks])):
        db.execute("insert into chunks (source, body, numbers) values (%s, %s, %s::vector)", (source, body, str(numbers)))


def search(db, question, source, limit):
    """Vector search: the chunks closest in meaning. <=> is pgvector's cosine distance, 0 means the same."""
    return db.execute("""
        select body, round((numbers <=> %(q)s::vector)::numeric, 4) as distance
        from chunks where source = %(source)s
        order by numbers <=> %(q)s::vector limit %(limit)s""",
        {"q": question_to_numbers(question), "source": source, "limit": limit}).fetchall()
