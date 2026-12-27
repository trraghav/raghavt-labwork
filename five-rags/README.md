# 5 Types of RAG in Postgres, Explained Simply: Open Source and EDB

[Read the post](https://raghavt.blog/5-types-of-rag-in-postgres-explained-simply-open-source-and-edb) · [Watch the video](https://www.youtube.com/watch?v=ResIivl391k)

An AI model has never read your manual, so it guesses. RAG (retrieval-augmented generation) finds the right page in your database first, and lets the model read it before it answers. There are five common ways to find that page. This lab builds all five.

![The five types and when to use them. Vector: start here. Hybrid: names and codes. Graph: connections. Agentic: more than one search. Multimodal: pictures.](overview.png)

You are a shop that sells coffee machines. Five questions come in, and each needs another type:

| Type | Question | How it finds the answer |
|---|---|---|
| [Vector](#step-4-vector-rag) | My coffee tastes weak. What do I do? | by meaning |
| [Hybrid](#step-5-hybrid-rag) | What does error E4 mean? | by meaning, and by the exact word |
| [Graph](#step-6-graphrag) | What if Supplier A closes? Which machines are affected? | by following links |
| [Agentic](#step-7-agentic-rag) | I am Anna. My machine leaks. Is the repair free? | the model decides where to look |
| [Multimodal](#step-8-multimodal-rag) | a photo of a red light, and "What does this light mean?" | by comparing pictures |

There are two tracks, with the same data, the same questions and the same models:

- **Track A, open source.** PostgreSQL with pgvector and Apache AGE. A small Python program does the work around the database, a model server runs the models, and LangGraph runs the agent. No account needed.
- **Track B, EDB.** PostgreSQL with EDB's extension AIDB, and Apache AGE from EDB. The work around the database is done in SQL. It needs an EDB subscription token.

You can do Track A alone: skip every part named "Track B". The shop, the people and all data are invented.

> [!WARNING]
> **Demo scripts, not for production.** The passwords are simple, and EDB's extension images are mounted in plain Docker, which is fine for a demo only. Test it in your own environment, at your own risk.

> [!IMPORTANT]
> **Track B needs your own EDB token.** It downloads images from EDB's registry. Track A needs no token. Never commit or share yours.

## In a hurry?

These commands take you to the first answer, vector RAG on Track A. You need Docker with 8 GB of memory, and 20 GB of free disk. The first run downloads the container images and 3.6 GB of models.

```
git clone https://github.com/trraghav/raghavt-labwork.git
cd raghavt-labwork/five-rags
docker compose up -d --wait open-app
docker compose exec open-app sh 1-prepare.sh
docker compose exec open-app python 3-load.py
docker compose exec open-app python 4-vector.py
```

Then go on with [step 5](#step-5-hybrid-rag), or read from here to understand each step. To remove everything: `docker compose down -v`.

## Five words you need

- **LLM**: the AI model that reads and writes text.
- **Chunk**: a small piece of a longer text, here one line of the manual.
- **Embedding**: a list of numbers that stands for the meaning of a text or a picture. This guide says "numbers".
- **Distance**: how far apart two lists of numbers are. 0 means the same; smaller is closer.
- **Pipeline**: the work that turns a text into chunks and numbers, and saves them.

## What you need

- Docker 28 or newer with Docker Compose.
- 8 GB of memory for Docker, and 20 GB of free disk.
- Internet for the images and the models. The models run on your machine, so no question and no data go to an AI service.
- For Track B: a subscription token from EDB. [How to get it](https://www.enterprisedb.com/docs/repos/getting_started/get_your_token/).

## What was tested, and what was not

Tested in December 2026 on one machine: a Mac with Apple silicon, Docker 29 with 4 CPUs and 8 GB of memory.

- Every step of both tracks, from a fresh copy of this folder. Each AI question was asked 3 times, and the answers were the same each time.
- The optional Vector Plus index: that it installs, and that Postgres can use it.

Not tested, so you may have to adapt something:

- Linux or Windows as the host, and Intel or AMD processors.
- The first download of the container images, and typing the token by hand. The images were already on my machine, and a script passed the token to the Vector Plus build.
- The speed of Vector Plus. Eight chunks are far too few to show it. The claim that it is faster than pgvector is EDB's.
- Large data. The shop has a handful of rows, so this lab says nothing about speed or answer quality at real size.
- LangGraph connected to EDB. Here LangGraph runs only on Track A.
- Apache AGE from EDB outside this lab. See the note in step 6.

## Get the files

```
git clone https://github.com/trraghav/raghavt-labwork.git
cd raghavt-labwork/five-rags
```

Put the folder somewhere inside your home directory, because some Docker setups on macOS cannot read files elsewhere. Run every command below in the folder that holds `compose.yaml`.

## Start

**Track A**

```sh
docker compose up -d --wait open-app
```

This starts three containers: `open-postgres` (the database), `open-models` (the model server) and `open-app` (the Python programs).

**Track B**

Log in once. The user is `k8s`. Type or paste your token when it asks for the password; do not put it in a file or in the command.

```
docker login docker.enterprisedb.com -u k8s
```

```sh
docker compose up -d --wait edb-postgres
```

Docker may print `Image mount is an experimental feature`. That is expected: Apache AGE and AIDB come as images that hold only files, and are mounted into Postgres.

The shop's tables are loaded at the start: `manual`, `notes`, `rules`, `orders` and `pictures`. To see them, read [files/data/shop.sql](files/data/shop.sql).

## Step 1. Prepare the models

**Track A.** Install the Python libraries and download four models, 3.6 GB.

```sh
docker compose exec open-app sh 1-prepare.sh
```

**Track B.** Register two models in SQL, 3.2 GB. AIDB downloads them and runs them inside Postgres.

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 1-prepare.sql
```

Both end with the model saying `ready`. Messages about downloads are normal, and so is the warning about unauthenticated requests: no Hugging Face account is needed.

| Model | What it does | Track A runs it in | Track B runs it in |
|---|---|---|---|
| Qwen3.5-4B | reads and writes text | llama.cpp | AIDB |
| BGE small en v1.5 | text to 384 numbers | llama.cpp | AIDB |
| BGE reranker v2 m3 | checks the order of search results | llama.cpp | AIDB |
| CLIP ViT-B/32 | picture to 512 numbers | the Python program | AIDB |

All of them run on the processor. No graphics card is needed.

## Step 2. See the problem

Ask the model about error E4 before it can see the manual.

**Track A**

```sh
docker compose exec open-app python 2-problem.py
```

```text
question: My coffee machine shows error E4. What does it mean?
answer without the manual: Error E4 on a coffee machine typically indicates a water level issue, such as the water tank being empty or the water level sensor being blocked.
```

**Track B**

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 2-problem.sql
```

```text
question: My coffee machine shows error E4. What does it mean?
answer without the manual: Error E4 on a coffee machine typically indicates a water supply issue, such as a blocked water line, a full water tank, or a disconnected water supply.
```

Both answers are guesses. On Track A one of the guesses is even right, the empty tank. On Track B the model guesses the opposite, a full tank. Our manual says: the water tank is empty. A guess can be right by luck, and you cannot tell from the way it sounds.

The outputs in this guide are real. Two kinds of lines are left out: `INFO` from EDB, and `::result`, which repeats a result in a form that a program can read.

## Step 3. Load: chunks and numbers

This happens before anyone asks a question. Cut the manual into chunks, turn each chunk into numbers, save both.

**Track A.** The program is the function `load` in [files/open/lib.py](files/open/lib.py).

```sh
docker compose exec open-app python 3-load.py
```

```text
chunks saved, each with 384 numbers. The first three numbers of each:
  For a stronger cup, use a finer grind.               [-0.0385, -0.0131, 0.0067]
  Fill the water tank before the first use.            [-0.0356, -0.0324, 0.0616]
  Clean the milk nozzle after every use.               [0.0056, -0.0104, 0.0487]
  Set the timer to start brewing in the morning.       [-0.0312, -0.0123, 0.0269]
  Error E1: the machine is too hot. Let it cool down.  [-0.0616, -0.0001, 0.0783]
  Error E4: the water tank is empty. Fill it up.       [-0.0663, -0.0309, 0.0477]
  Error E7: the bean container is empty. Add beans.    [-0.0267, -0.008, 0.0706]
  Error E9: the drip tray is full. Empty it.           [-0.068, -0.0161, 0.0418]
```

**Track B.** Two pipelines, made in SQL: [files/edb/3-load.sql](files/edb/3-load.sql).

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 3-load.sql
```

```text
                        chunk                        | numbers |               first_three
-----------------------------------------------------+---------+-----------------------------------------
 For a stronger cup, use a finer grind.              |     384 | {-0.038521893,-0.013161047,0.006742542}
 Fill the water tank before the first use.           |     384 | {-0.035562385,-0.032317635,0.061586767}
 Clean the milk nozzle after every use.              |     384 | {0.0056450213,-0.010379801,0.048673276}
 Set the timer to start brewing in the morning.      |     384 | {-0.03114272,-0.012306414,0.02686747}
 Error E1: the machine is too hot. Let it cool down. |     384 | {-0.06157173,-5.1959687e-05,0.0782278}
 Error E4: the water tank is empty. Fill it up.      |     384 | {-0.066341355,-0.030877264,0.047670435}
 Error E7: the bean container is empty. Add beans.   |     384 | {-0.026683882,-0.007951703,0.070589535}
 Error E9: the drip tray is full. Empty it.          |     384 | {-0.06808112,-0.016111024,0.041840535}
```

The numbers are almost the same on both tracks, because the embedding model is the same. Only the last digits can differ.

## Step 4. Vector RAG

**What it is:** search by meaning, so "weak" finds "stronger".

**Question:** My coffee tastes weak. What do I do?

**Track A**

```sh
docker compose exec open-app python 4-vector.py
```

```text
question: My coffee tastes weak. What do I do?
find: the closest chunks
  0.3589  For a stronger cup, use a finer grind.
  0.4271  Error E7: the bean container is empty. Add beans.
  0.4465  Error E9: the drip tray is full. Empty it.
add and write:
  answer: For a stronger cup, use a finer grind.

Now the manual changes: 'use a finer grind' becomes 'use a finer grind and less water'
  search finds:            For a stronger cup, use a finer grind.
  after loading it again:  For a stronger cup, use a finer grind and less water.
```

**Track B**

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 4-vector.sql
```

```text
question: My coffee tastes weak. What do I do?
find: the closest chunks
 distance |                       chunk
----------+---------------------------------------------------
   0.3589 | For a stronger cup, use a finer grind.
   0.4272 | Error E7: the bean container is empty. Add beans.
   0.4465 | Error E9: the drip tray is full. Empty it.

find, add and write in one statement
answer: For a stronger cup, use a finer grind.
Now the manual changes: "use a finer grind" becomes "use a finer grind and less water"
                 search_finds_at_once
-------------------------------------------------------
 For a stronger cup, use a finer grind and less water.
```

The second half changes the manual. On Track A the search still finds the old text, until your program loads the manual again. On Track B the pipeline is set to `Live`, so the new text is there at once. (`Live` is not the default: you ask for it, as `3-load.sql` does.) Both scripts put the old text back.

**What EDB took over:** the program that cuts the text, makes the numbers and keeps them up to date.

### Optional, Track B: the Vector Plus index

Vector Plus is EDB's own index for these numbers. It puts similar numbers into groups and opens only the nearest groups. It is meant for large tables; here you only see that it works, with eight chunks.

EDB publishes it as a package, so you build a small image from it. The package is licensed: keep the image on your machine. Paste the first line, then your token, then press Enter. The token is not shown and is not saved in the image.

```
read -rs EDB_SUBSCRIPTION_TOKEN && export EDB_SUBSCRIPTION_TOKEN
```

```sh
docker build --secret id=edb_token,env=EDB_SUBSCRIPTION_TOKEN -t local/five-rags-vectorplus:0.1.0 files/edb/vectorplus
```

```sh
unset EDB_SUBSCRIPTION_TOKEN
docker compose -f compose.yaml -f files/edb/vectorplus/compose.yaml up -d --wait edb-postgres
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f vectorplus/vectorplus.sql
```

```text
only the index differs
 knowledge_base |                                                          index
----------------+-------------------------------------------------------------------------------------------------------------------------
 manual_kb      | CREATE INDEX vdx_manual_kb ON public.manual_kb USING hnsw (value vector_cosine_ops) WITH (m='16', ef_construction='64')
 manual_plus_kb | CREATE INDEX vdx_manual_plus_kb ON public.manual_plus_kb USING ivfplus (value vector_cosine_ops)

the same question
 distance |                       chunk
----------+---------------------------------------------------
   0.3589 | For a stronger cup, use a finer grind.
   0.4272 | Error E7: the bean container is empty. Add beans.
   0.4465 | Error E9: the drip tray is full. Empty it.

Postgres reads eight chunks without any index. Told not to, it uses Vector Plus:
                                                            QUERY PLAN
-----------------------------------------------------------------------------------------------------------------------------------
 Limit
   ->  Index Scan using vdx_manual_plus_kb on manual_plus_kb
         Order By: (value <=> aidb.encode_text_query('bge-small-en-v1.5-f16'::text, 'My coffee tastes weak. What do I do?'::text))
```

## Step 5. Hybrid RAG

**What it is:** search twice, by meaning and for the exact word, then merge the two lists.

**Question:** What does error E4 mean?

**Track A**

```sh
docker compose exec open-app python 5-hybrid.py
```

```text
question: What does error E4 mean?
find: place by meaning, place by the exact word E4, merged score
  0.03279  meaning 1 (0.3087)  word 1  Error E4: the water tank is empty. Fill it up.
  0.01613  meaning 2 (0.3433)  word -  Error E1: the machine is too hot. Let it cool down.
  0.01587  meaning 3 (0.4057)  word -  Error E9: the drip tray is full. Empty it.
  0.01563  meaning 4 (0.4478)  word -  Error E7: the bean container is empty. Add beans.
optional: a second model checks the order again
    2.63  Error E4: the water tank is empty. Fill it up.
   -5.00  Error E1: the machine is too hot. Let it cool down.
   -7.29  Error E7: the bean container is empty. Add beans.
   -8.00  Error E9: the drip tray is full. Empty it.
add and write:
  answer: Error E4 means the water tank is empty.
```

**Track B**

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 5-hybrid.sql
```

```text
question: What does error E4 mean?
find: place by meaning, place by the exact word E4, merged score
  score  | by_meaning | distance | by_word |                        chunk
---------+------------+----------+---------+-----------------------------------------------------
 0.03279 |          1 |   0.3087 |       1 | Error E4: the water tank is empty. Fill it up.
 0.01613 |          2 |   0.3432 |         | Error E1: the machine is too hot. Let it cool down.
 0.01587 |          3 |   0.4057 |         | Error E9: the drip tray is full. Empty it.
 0.01563 |          4 |   0.4479 |         | Error E7: the bean container is empty. Add beans.

optional: a second model checks the order again, with one function call
 score |                        chunk
-------+-----------------------------------------------------
  2.63 | Error E4: the water tank is empty. Fill it up.
 -4.59 | Error E1: the machine is too hot. Let it cool down.
 -6.69 | Error E7: the bean container is empty. Add beans.
 -6.93 | Error E9: the drip tray is full. Empty it.

add and write
answer: Error E4 means the water tank is empty.
```

By meaning, E4 is first, but E1 is close behind (0.3087 and 0.343): all error messages look alike. Only E4 has the exact word, so the merge puts it clearly on top. On both tracks the two searches and the merge are one SQL statement, inside Postgres. The reranker is a second model that reads the question and each chunk together. Here it agrees.

**What EDB took over:** the reranker is one function in the query, not one more service to call. The merge is still your own SQL.

## Step 6. GraphRAG

**What it is:** save what is connected to what, and follow the links.

**Question:** What if Supplier A closes? Which machines are affected?

No single note has the answer. One says that Supplier A makes the pump; two others say which machines use the pump.

**Track A**

```sh
docker compose exec open-app python 6-graph.py
```

```text
step one, before anyone asks: the LLM reads each note and writes one link
  Supplier A makes the pump.         -> (supplier a) -[makes]-> (pump)
  The pump is used in the Mini.      -> (pump) -[used in]-> (mini)
  The pump is used in the Pro.       -> (pump) -[used in]-> (pro)
  Supplier B makes the grinder.      -> (supplier b) -[makes]-> (grinder)
  The grinder is used in the Max.    -> (grinder) -[used in]-> (max)
step two, the question: What if Supplier A closes? Which machines are affected?
  the name closest to the question: supplier a
  the links from there: supplier a makes pump. pump used in mini. pump used in pro
  answer: If Supplier A closes, both the mini and pro machines are affected because they both use the pump made by Supplier A.
```

**Track B**

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 6-graph.sql
```

```text
step one, before anyone asks: the LLM reads each note and writes one link
              note               |    src     |   rel   |   dst
---------------------------------+------------+---------+---------
 Supplier A makes the pump.      | supplier a | makes   | pump
 The pump is used in the Mini.   | pump       | used in | mini
 The pump is used in the Pro.    | pump       | used in | pro
 Supplier B makes the grinder.   | supplier b | makes   | grinder
 The grinder is used in the Max. | grinder    | used in | max

step two, the question: What if Supplier A closes? Which machines are affected?
find the name closest to it
supplier a
then follow the links from there, with Cypher, the language of Apache AGE
supplier a makes pump. pump used in mini. pump used in pro
add and write
answer: If Supplier A closes, both the mini and pro machines will be affected because they both use the pump made by Supplier A.
```

**What EDB took over:** the calls to the LLM. They are part of the SQL, so no program is needed around it. You still design the graph yourself: which links exist, and what the LLM is asked to write down.

EDB's [support table](https://www.enterprisedb.com/docs/pg_extensions/) lists Apache AGE for virtual machines and physical servers, not for Kubernetes. The image used here is in EDB's registry and works in this lab; ask EDB before you rely on it.

## Step 7. Agentic RAG

**What it is:** the LLM decides where to look, checks if that is enough, and looks again if not.

**Question:** I am Anna. My machine leaks. Is the repair free?

The answer is in two places: when Anna bought the machine (`orders`), and what the warranty says (`rules`).

**Track A.** LangGraph runs the agent in the Python program and saves each step in Postgres.

```sh
docker compose exec open-app python 7-agent.py
```

```text
question: I am Anna. My machine leaks. Is the repair free?
  the LLM calls find_order {'customer': 'Anna'}
    find_order returns: Mini coffee machine, bought on 2026-03-11, 9 months ago
  the LLM calls search_rules {'looking_for': 'repair free'}
    search_rules returns: Warranty: repairs are free for 2 years from the day you bought the machine. Leaks are covered.
  answer: Yes, the repair is free. Your machine is under a 2-year warranty, which covers leaks.
  steps saved in Postgres: 7
```

**Track B.** The agent, its two tools and what it may read are made in SQL. It runs inside Postgres.

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 7-agent.sql
```

```text
question: I am Anna. My machine leaks. Is the repair free?
what the LLM called, from the log that AIDB keeps in Postgres
     tool     |              arguments
--------------+-------------------------------------
 find_order   | {"customer": "Anna"}
 search_rules | {"looking_for": "leak repair free"}

answer: Yes, the repair is free. Your machine is under the 2-year warranty which covers leaks.
```

Anna bought the machine 9 months ago and repairs are free for 2 years, so the answer is yes.

**What EDB took over:** the program that runs the agent. Its rights are Postgres rights, and AIDB logs every call of a tool.

## Step 8. Multimodal RAG

**What it is:** more than one kind of data, here pictures and text.

**Question:** the photo [customer-red-light.png](files/data/pictures/customer-red-light.png), and in words: What does this light mean?

The photo finds the closest picture in Postgres. The LLM then gets two texts: the customer's written question, and the text saved next to that picture. The photo itself does not go to the LLM.

**Track A**

```sh
docker compose exec open-app python 8-picture.py
```

```text
question: the photo customer-red-light.png, and: What does this light mean?
find: the closest pictures of the manual
  0.0788  light-red.png          Red light: time to clean the machine.
  0.1046  light-green.png        Green light: ready to brew.
  0.1125  light-blue.png         Blue light: the machine is heating up.
  0.3769  espresso-machine.jpg   -
add and write:
  answer: The red light means it is time to clean the machine.
```

**Track B**

```sh
docker compose exec edb-postgres psql -X -v ON_ERROR_STOP=1 -f 8-picture.sql
```

```text
question: the photo customer-red-light.png, and: What does this light mean?
find: the closest pictures of the manual
 distance |         name         |                meaning
----------+----------------------+----------------------------------------
   0.0632 | light-red.png        | Red light: time to clean the machine.
   0.0722 | light-blue.png       | Blue light: the machine is heating up.
   0.0790 | light-green.png      | Green light: ready to brew.
   0.3267 | espresso-machine.jpg |

add and write
answer: The red light means it is time to clean the machine.
```

The red light is closest on both tracks. The three lights look much alike, so their distances are close too. The numbers differ a little between the tracks, probably because the two programs prepare a picture in slightly different ways.

**What EDB took over:** the program that turns pictures into numbers. The pipeline and the search are the same as for text.

## Look around (optional)

```
docker compose exec open-postgres psql
docker compose exec edb-postgres psql
```

Try `select * from orders;` or, on Track A, `select id, body from chunks;`. Leave with `\q`. Every step can run again.

## Clean up

This stops the containers and deletes the data and the models.

```sh
docker compose down -v
```

If you logged in for Track B, Docker remembers the login. Remove it with `docker logout docker.enterprisedb.com`.

The images stay. `docker image ls` lists them and `docker image rm <name>` removes one.

## If your output differs

- **Words.** The models run with temperature 0, which means that they always take the most likely word. Another processor can still give other words. The facts should be the same.
- **Dates.** Anna's order is always 9 months old, so the date moves with the day you run this.
- **Killed, or no memory.** Give Docker more memory, or run one track at a time: `docker compose stop open-models` before Track B.

## How this matches the post

The post explains the five types and shows one of them in code. The steps are only here.

| In the post | Here |
|---|---|
| The opening question about error E4 | Step 2 |
| What is RAG: chunks and numbers | Steps 1 and 3 |
| The five types, with the answers of Track A | Steps 4 to 8 |
| A small example: vector RAG in open-source Postgres | Steps 3 and 4, Track A: [files/open/lib.py](files/open/lib.py) |
| Open source and EDB | "What EDB took over" in steps 4 to 8 |
| Vector Plus | The optional part of step 4 |

## Versions

| | Track A, open source | Track B, EDB |
|---|---|---|
| PostgreSQL | 18.7, community | 18.7, community, in EDB's image |
| pgvector | 1.0.0 | 0.8.7 |
| Apache AGE | 1.7.0 | EDB package 1.7.0.1 |
| Around it | llama.cpp server 1.2.0, Python 3.13.18, LangGraph 1.3.6, FastEmbed 0.10.0 | AIDB 7.11.0, optional Vector Plus 0.1.0 |

Every image is pinned in [compose.yaml](compose.yaml), every Python library in [files/open/requirements.txt](files/open/requirements.txt), and every model file to one version in [files/open/download.py](files/open/download.py) and [files/edb/1-prepare.sql](files/edb/1-prepare.sql). AIDB chooses the version of its own two models itself.

AGE is 1.7.0 on purpose: 1.8.0 has an [open bug](https://github.com/apache/age/issues/2500) in which one kind of query stops the server.

## Documentation

- Open source: [pgvector](https://github.com/pgvector/pgvector), [full-text search](https://www.postgresql.org/docs/18/textsearch-controls.html), [Apache AGE](https://age.apache.org/age-manual/master/intro/cypher.html), [LangGraph](https://docs.langchain.com/oss/python/langgraph/overview), [LangGraph in Postgres](https://github.com/langchain-ai/langgraph/tree/main/libs/checkpoint-postgres), [llama.cpp server](https://github.com/ggml-org/llama.cpp/blob/master/tools/server/README.md), [FastEmbed](https://github.com/qdrant/fastembed)
- EDB: [pipelines](https://www.enterprisedb.com/docs/aidb/latest/data-pipelines/), [chunking](https://www.enterprisedb.com/docs/aidb/latest/data-pipelines/pipeline-steps/), [keeping numbers up to date](https://www.enterprisedb.com/docs/aidb/latest/data-pipelines/orchestration/auto-processing/), [search](https://www.enterprisedb.com/docs/aidb/latest/knowledge-bases/), [hybrid search](https://www.enterprisedb.com/docs/aidb/latest/knowledge-bases/hybrid-search/), [reranker](https://www.enterprisedb.com/docs/aidb/latest/sql-functions/rerank-text/), [models](https://www.enterprisedb.com/docs/aidb/latest/integrating-models/integrated-models/), [agents](https://www.enterprisedb.com/docs/aidb/latest/agents/), [tools](https://www.enterprisedb.com/docs/aidb/latest/tools/custom-sql-tools/), [Vector Plus](https://www.enterprisedb.com/docs/vector-plus/latest/), [Apache AGE](https://www.enterprisedb.com/docs/pg_extensions/apache_age/)
- Models: [Qwen3.5-4B](https://huggingface.co/unsloth/Qwen3.5-4B-GGUF), [BGE small](https://huggingface.co/BAAI/bge-small-en-v1.5), [BGE reranker](https://huggingface.co/BAAI/bge-reranker-v2-m3), [CLIP](https://huggingface.co/Qdrant/clip-ViT-B-32-vision)
- The pictures: [files/data/pictures/sources.txt](files/data/pictures/sources.txt)

---
Copyright 2026 Raghavendra Rao. Scripts: [Apache 2.0](../LICENSE). Text and overview picture: [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). Pictures of machines, kettle, jug and beans: Wikimedia Commons, see [NOTICE](../NOTICE).
