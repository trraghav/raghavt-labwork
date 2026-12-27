# Your AI Is Reading Yesterday's Manual: 4 Types of RAG in EDB Postgres

[Read the post](https://raghavt.blog/your-ai-is-reading-yesterdays-manual-4-types-of-rag-in-edb-postgres) · [Watch the video](https://www.youtube.com/watch?v=CsedM-BT3K0)

A coffee machine shop replaces its PDF manual. The old one says: clean the machine with vinegar. The new one says: never use vinegar. The shop's assistant still gives the old answer, because it searches a copy of the text that nobody updated. In this lab you see that happen, fix it with one setting, and then use the same database for four types of RAG (retrieval-augmented generation).

![The question goes from the shop chat to the embedding model in AIDB, then to the chunks and their numbers in the tables. The LLM, also in AIDB, writes the answer. All of it is inside EDB Postgres.](overview.png)

| Type | Question | How it finds the answer |
|---|---|---|
| [Vector](#step-2-vector-rag-load-the-pdf-and-ask) | Can I clean my machine with vinegar? | by meaning |
| [Hybrid](#step-6-hybrid-rag) | What does E7 mean? | by meaning, and by the exact word |
| [Multimodal](#step-7-multimodal-rag) | a photo of a red light, and "What do I do now?" | by comparing pictures, then by meaning |
| [Agentic](#step-8-agentic-rag) | I am Anna. My machine leaks. Is my repair free? | the model decides where to look |

Everything runs in one container: Postgres with EDB's extension AIDB, which also runs the models. The shop, the people and all data are invented.

> [!WARNING]
> **Demo scripts, not for production.** Simple settings, no password, invented data. Test them in your own environment, at your own risk.

> [!IMPORTANT]
> **Mandatory: your own EDB token.** The images come from EDB's registry, and AIDB needs an EDB subscription. Never commit or share your token.

## In a hurry?

These commands take you to the old answer and the fix.

```
git clone https://github.com/trraghav/raghavt-labwork.git
cd raghavt-labwork/edb-rag-assistant
docker login docker.enterprisedb.com -u k8s
docker compose up -d --wait
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 1-prepare.sql
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 2-pipeline.sql
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 3-replace.sql
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 4-live.sql
```

Then go on with [step 5](#step-5-delete-a-pdf), or read from here to understand each step. To remove everything: `docker compose down -v`.

## Words you need

- **LLM**: the AI model that reads and writes text.
- **Chunk**: a small piece of a longer text, here about one line of the manual.
- **Embedding**: a list of numbers that stands for the meaning of a text or a picture. This guide says "numbers".
- **Pipeline**: the work that turns the PDF into chunks and numbers, and saves them.

## What you need

- Docker 28 or newer with Docker Compose, 8 GB of memory for Docker, and 20 GB of free disk.
- Internet for the images and the models (3.9 GB of models). The models run on your machine, so no question and no data go to an AI service.
- A subscription token from EDB. [How to get it](https://www.enterprisedb.com/docs/repos/getting_started/get_your_token/).

## What was tested, and what was not

Tested in December 2026 on one machine: a Mac with Apple silicon, Docker 29 with 4 CPUs and 8 GB of memory.

- Every step below, from a fresh copy of this folder.
- Before that, in my own lab with the same data and models, each AI question was asked 3 times. The answers had the same facts each time.

Not tested, so you may have to adapt something:

- Linux or Windows as the host, and Intel or AMD processors.
- The first download of the container images, and typing the token by hand. The images were already on my machine.
- `Background`, the other way to update automatically. What this guide says about it comes from the EDB docs.
- Scanned PDFs, long PDFs, large data or many users. The manuals here have one page with selectable text, so this lab says nothing about speed or answer quality at real size.

## Get the files

```
git clone https://github.com/trraghav/raghavt-labwork.git
cd raghavt-labwork/edb-rag-assistant
```

Put the folder somewhere inside your home directory, because some Docker setups on macOS cannot read files elsewhere. Run every command below in the folder that holds `compose.yaml`.

## Start

Log in once. The user is `k8s`. Type or paste your token when it asks for the password; do not put it in a file or in the command.

```
docker login docker.enterprisedb.com -u k8s
```

```sh
docker compose up -d --wait
```

Docker may print `Image mount is an experimental feature`. That is expected: AIDB comes as an image that holds only files, and is mounted into Postgres.

The shop's tables are loaded at the start: `manuals`, `rules`, `orders`, `supplier_prices` and `pictures`. The PDFs are rows in `manuals`. You can open them too: [old manual](files/data/pdf/mini-manual-old.pdf), [new manual](files/data/pdf/mini-manual-new.pdf), [descaling tips](files/data/pdf/descaling-tips.pdf).

The outputs in this guide are real. Some lines are left out: `INFO` and `NOTICE` messages, and empty results.

## Step 1. Prepare the models

Register two models in SQL. AIDB downloads them, 3.2 GB, and runs them inside Postgres.

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 1-prepare.sql
```

It ends with the model saying `ready`.

| Model | What it does |
|---|---|
| Qwen3.5-4B | the LLM: reads and writes text |
| BGE small en v1.5 | text to 384 numbers |
| BGE reranker v2 m3 | checks the order of search results |
| CLIP | picture to numbers |

All of them run on the processor. No graphics card is needed.

## Step 2. Vector RAG: load the PDF and ask

One pipeline reads the PDFs, cuts the text into chunks, and turns each chunk into numbers. Then the question is turned into numbers too, and the closest chunks go to the LLM.

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 2-pipeline.sql
```

```text
 pipeline | auto processing |  Status
----------+-----------------+----------
 manual   | Disabled        | UpToDate

question: Can I clean my machine with vinegar?
 place | distance |                                   chunk
-------+----------+---------------------------------------------------------------------------
     1 |   0.2118 | Cleaning Once a month, rinse the machine with a mix of water and vinegar.
     2 |   0.3894 | Descaling To remove limescale, fill the tank with lemon juice and water.
     3 |   0.4094 | Descaling tips Mini coffee machine

answer: Yes, you can clean your machine with vinegar by rinsing it with a mix of water and vinegar once a month.
```

That is right, for the first version of the manual. The script did not mention automatic updates, so they are `Disabled`.

## Step 3. Replace the PDF: still the old answer

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 3-replace.sql
```

```text
what the pipeline says about itself
 pipeline | auto processing | table: unprocessed rows |  Status
----------+-----------------+-------------------------+----------
 manual   | Disabled        |                       0 | UpToDate

question: Can I clean my machine with vinegar?
answer: Yes, you can clean your machine with vinegar by rinsing it with a mix of water and vinegar once a month.
```

The table holds the new PDF, but the search still reads the old chunks. The pipeline even says `UpToDate`: while automatic updates are off, it does not notice the change.

## Step 4. The fix: Live

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 4-live.sql
```

The script switches the pipeline to `Live` and runs it once to catch up. The switch alone does not repair the old copy.

```text
question: Can I clean my machine with vinegar?
answer: No, you should never use vinegar because it damages the seals. Instead, clean the machine with a cleaning tablet.

from now on, saving the PDF is enough. First the old one, then the new one again:
Time: 47.001 ms
                                saved_chunk
---------------------------------------------------------------------------
 Cleaning Once a month, rinse the machine with a mix of water and vinegar.

Time: 46.129 ms
                                                       saved_chunk
--------------------------------------------------------------------------------------------------------------------------
 Cleaning Clean with a cleaning tablet: put it in the tank, run it empty, rinse. Never use vinegar, it damages the seals.
```

Under `Live`, the copy is updated in the same transaction as the PDF, so the save takes longer. Without it, the same save took about 1 ms here. Times depend on your machine. For large loads the EDB docs describe `Background`: the save is quick, and the copy follows a little later.

## Step 5. Delete a PDF

The shop withdraws the descaling tips. One `delete` removes the PDF, its chunks and its numbers.

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 5-delete.sql
```

```text
before
question: How do I remove limescale?
answer: To remove limescale, fill the tank with lemon juice and water.

after: delete from manuals where id = 2
 its_chunks | its_numbers
------------+-------------
          0 |           0

question: How do I remove limescale?
answer: The provided text does not contain instructions on how to remove limescale. It only advises using a cleaning tablet in the tank, running it empty, and rinsing.
```

## Step 6. Hybrid RAG

Search the same chunks twice, by meaning and for the exact word, then merge the two lists.

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 6-hybrid.sql
```

```text
question: What does E7 mean?
1. by meaning only
 place | distance |                              chunk
-------+----------+-----------------------------------------------------------------
     1 |   0.4414 | Error codes Error E1: the machine is too hot. Let it cool down.
     2 |   0.4474 | Red light The red light means: time to clean the machine.
     3 |   0.4781 | Error E7: the bean container is empty. Add beans.

2. by the exact word only
 place |                       chunk
-------+---------------------------------------------------
     1 | Error E7: the bean container is empty. Add beans.

3. merged with reciprocal rank fusion
  score  | by_meaning | by_word |                              chunk
---------+------------+---------+-----------------------------------------------------------------
 0.03227 |          3 |       1 | Error E7: the bean container is empty. Add beans.
 0.01639 |          1 |         | Error codes Error E1: the machine is too hot. Let it cool down.

5. answer, from the first chunk of the merged list
answer: Error E7 means the bean container is empty and you need to add beans.
```

By meaning alone, E7 is only third. The word search finds it at once, and the merge puts it first. In part 4 of the output, the reranker reads the question with each chunk and agrees. The merge is your own SQL; the reranker is one function, `aidb.rerank_text()`.

## Step 7. Multimodal RAG

The question is the photo [customer-red-light.png](files/data/pictures/customer-red-light.png), and in words: What do I do now?

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 7-picture.sql
```

```text
1. closest pictures
 place | distance |         name         |                meaning
-------+----------+----------------------+----------------------------------------
     1 |   0.0632 | light-red.png        | Red light: time to clean the machine.
     2 |   0.0722 | light-blue.png       | Blue light: the machine is heating up.
     3 |   0.0790 | light-green.png      | Green light: ready to brew.

3. answer. The LLM gets text only, it never sees the photo
answer: Put a cleaning tablet in the tank and run the machine empty. Rinse the machine afterwards. Do not use vinegar as it damages the seals.
```

A picture model turns the photo into numbers, and Postgres finds the closest saved picture. The text saved next to it is used for a second search, in the manual. The red light wins by a small margin, so try this with your own photos before you rely on it.

## Step 8. Agentic RAG

The answer is in two places: when Anna bought the machine, and what the shop rules say. The script creates an agent in SQL with three tools: one for the orders, one for the rules, one for the manual. Each question to the agent takes about a minute here.

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 8-agent.sql
```

```text
question: I am Anna. My machine leaks. Is my repair free?
     step      |                                                    what
---------------+-------------------------------------------------------------------------------------------------------------
 tool_call     | find_order {"customer": "Anna"}
 tool_response | [{"fact":"Mini coffee machine, bought on 2026-03-11, 9 months ago"}]
 tool_call     | search_rules {"looking_for": "leak repair warranty"}
 tool_response | [{"fact":"Warranty: repairs are free for 2 years from the day you bought the machine. Leaks are covered."}]

answer: Your repair is free. Leaks are covered under the 2-year warranty from your purchase date.
```

The agent did not open the manual, because it did not need it.

## Step 9. What the agent may not read

The agent gets one more tool, for the supplier prices. Its Postgres role has no right to read that table. A second agent, with a role that has the right, gets the same question.

```sh
docker compose exec postgres psql -X -v ON_ERROR_STOP=1 -f 9-prices.sql
```

```text
1. repair_agent, with the role manual_agent_reader
question: What does our supplier charge for the pump?
 tool_call     | supplier_price {"part": "pump"}
 tool_response | Tool error: permission denied for table supplier_prices
answer: Sorry, I don't have access to the supplier price information for the pump.

2. buyer_agent, with the role manual_buyer
question: What does our supplier charge for the pump?
 tool_call     | supplier_price {"part": "pump"}
 tool_response | [{"part":"pump","price_eur":11.4,"supplier":"Supplier A"}]
answer: Our supplier charges €11.40 for the pump.
```

Postgres refuses, not the prompt.

## Look around (optional)

```
docker compose exec postgres psql
```

Try `select source_id, value from manual_chunks;` or `select * from aidb.pipeline_metrics;`. Leave with `\q`.

To see the old answer again, start at step 2: it goes back to the first manual, with automatic updates off.

## Clean up

This stops the container and deletes the data and the models.

```sh
docker compose down -v
```

Docker remembers the login. Remove it with `docker logout docker.enterprisedb.com`. The images stay: `docker image ls` lists them and `docker image rm <name>` removes one.

## If your output differs

- **Words.** The LLM runs with temperature 0, which means that it always takes the most likely word. Another processor can still give other words. The facts should be the same.
- **Dates.** Anna's order is always 9 months old, so the date moves with the day you run this.
- **Killed, or no memory.** Give Docker more memory.

## How this matches the post

| In the post | Here |
|---|---|
| Why the answer is old | Steps 2 and 3 |
| 1. Vector RAG, the fix and the delete | Steps 2, 4 and 5 |
| 2. Hybrid RAG | Step 6 |
| 3. Multimodal RAG | Step 7 |
| 4. Agentic RAG | Steps 8 and 9 |
| GraphRAG, only mentioned in the post | Not here. See [five-rags, step 6](../five-rags/README.md#step-6-graphrag) |

The second agent in step 9, the one that may read the prices, is only here.

## Versions

PostgreSQL 18.7 (community, in EDB's image) with AIDB 7.11.0. The images are pinned in [compose.yaml](compose.yaml), and the two downloaded models in [files/1-prepare.sql](files/1-prepare.sql). AIDB chooses the version of its own two models itself.

## Documentation

- [Pipelines](https://www.enterprisedb.com/docs/aidb/latest/data-pipelines/), [automatic updates](https://www.enterprisedb.com/docs/aidb/latest/data-pipelines/orchestration/auto-processing/), [hybrid search](https://www.enterprisedb.com/docs/aidb/latest/knowledge-bases/hybrid-search/), [reranker](https://www.enterprisedb.com/docs/aidb/latest/sql-functions/rerank-text/), [agents](https://www.enterprisedb.com/docs/aidb/latest/agents/creating-agents/)
- Models: [Qwen3.5-4B](https://huggingface.co/unsloth/Qwen3.5-4B-GGUF), [BGE small](https://huggingface.co/BAAI/bge-small-en-v1.5), [BGE reranker](https://huggingface.co/BAAI/bge-reranker-v2-m3)
- The pictures: [files/data/pictures/sources.txt](files/data/pictures/sources.txt)

---
Copyright 2026 Raghavendra Rao. Scripts: [Apache 2.0](../LICENSE). Text and overview picture: [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). Pictures of machines, kettle, jug and beans: Wikimedia Commons, see [NOTICE](../NOTICE).
