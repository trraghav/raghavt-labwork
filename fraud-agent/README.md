# Turn Postgres into an AI fraud analyst

[Read the post](https://raghavt.blog/turn-postgres-into-an-ai-fraud-analyst-with-edb-extensions) · [Watch the video](https://www.youtube.com/watch?v=Am13gAejTKw)

A card pays in Mumbai and two minutes later in Singapore. The bank blocks it. Was it a thief or the customer?

An AI agent inside Postgres collects the evidence: live payments, three years of history in object storage, the bank's policy, closed cases and the travel desk. It drafts the case, and the analyst decides. The bank, the people, the cards and the policy are invented.

This is the next part of [fraud-investigation](../fraud-investigation/), which finds such a card. You can run this one on its own.

> [!WARNING]
> **Demo scripts, not for production.** The passwords are simple and Postgres trusts most local connections. EDB's extension images are mounted in plain Docker, which is fine for a demo only. Test it in your own environment, at your own risk.

> [!IMPORTANT]
> **Mandatory: your own EDB token.** This use case uses the EDB extensions AIDB, PGAA and PGFS, which Docker downloads from EDB's registry. You need your own EDB subscription token. No token is included here. Never commit or share yours.

## What you need

- Docker with Docker Compose 2.35 or newer, with 4 CPUs and 8 GB of memory for Docker
- About 10 GB of free disk space, and port 9001 free
- An EDB subscription token that gives access to `docker.enterprisedb.com/k8s`
- Internet access for the images and a 2.7 GB model from Hugging Face

Tested on a Mac with Apple silicon, not on an Intel or AMD machine.

## Software

| Software | Version | From |
|---|---|---|
| PostgreSQL | 18.7 | open source |
| `aidb` | 7.11.0 | EDB |
| `pgfs` | 4.0.0 | EDB |
| `pgaa` | 1.12.0 | EDB |
| `vector` (pgvector) | 0.8.7 | open source |
| Qwen3.5-4B, the model | Q4_K_M file | open model, Apache 2.0 |
| Silo, a community build of MinIO | 2026-12-16 | open source |

## Start

Log in once. Docker asks for the password: paste your EDB token there, not into the command.

```sh
docker login docker.enterprisedb.com -u k8s
```

Then, in this folder:

```sh
docker compose up -d --wait
```

The first start downloads the images and creates 3 million payments.

## Steps

Run them in this order.

```sh
docker compose exec postgres sh /steps/1-model.sh
docker compose exec postgres sh /steps/2-search.sh
docker compose exec postgres sh /steps/3-context.sh
docker compose exec postgres sh /steps/4-agent.sh
docker compose exec postgres sh /steps/5-asha.sh
docker compose exec postgres sh /steps/6-ravi.sh
docker compose exec postgres sh /steps/7-next-day.sh
docker compose exec postgres sh /steps/8-card-number.sh
docker compose exec postgres sh /steps/9-mcp.sh
docker compose exec postgres sh /steps/10-audit.sh
```

| Step | What it does | What you should see |
|---|---|---|
| 1 | Downloads the model and registers it in AIDB | `fraud_llm` in the list of models |
| 2 | Makes the policy PDF and the closed cases searchable by meaning | the policy rule about a relative, and three similar cases |
| 3 | Describes the tables, so that the agent finds the right one | `customer_contacts` comes first for a phone number |
| 4 | Creates the role `fraud_reader`, the tools and the agent | the agent, and the list of its tools |
| 5 | Asks "Was Asha's card theft?" | `Verdict: Likely theft` |
| 6 | Asks the same about Ravi's card, which has the same five payments | `Verdict: Likely family` |
| 7 | Starts a new session with the analyst's note from step 5 | her signed statement is still open |
| 8 | Asks for the full card number | `denied`. If the model did not try, run the step again |
| 9 | Lets programs outside in through MCP, with two logins | the same verdict for Asha, and a refused card number |
| 10 | Shows every query of the agents, and takes away a right that was never used | `customer_contacts` |

Steps 5 to 9 use the model on the CPU, so each answer takes a few minutes. The model writes its answer new each time: your wording and times will differ.

In my own small test the verdict was right in 10 of 10 questions for each card. One of the answers had a mistake in its policy check.

## Look around

- SQL: `docker compose exec postgres psql -h 127.0.0.1 -U postgres bank`
- The SQL behind the steps: [files/sql](files/sql/)
- The policy PDF in object storage: http://localhost:9001/browser/policies, user `demo`, password `demodemo`

## Clean up

This stops the containers and deletes their data and the model:

```sh
docker compose down -v
```

To remove the saved EDB login as well: `docker logout docker.enterprisedb.com`

---
Copyright 2026 Raghavendra Rao. Scripts: [Apache 2.0](../LICENSE). Text: [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). See [NOTICE](../NOTICE).
