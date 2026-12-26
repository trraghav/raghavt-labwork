# Find card fraud in Postgres with PGAA

**Read the post:** [Finding Card Fraud in Postgres with PGAA](https://raghavt.blog/finding-card-fraud-in-postgres-with-pgaa)<br>
**Watch the video:** [Postgres Analytics with EDB PGAA: 3 Years of Payments, One Query](https://www.youtube.com/watch?v=YfxSHpcsWTY)

At 2:14 a.m. a card pays in Mumbai. Two minutes later it pays in Singapore, then three more times. To decide, an analyst needs what happened seconds ago, what is normal for this card, and who the customer is.

EDB Analytics Accelerator (PGAA) keeps a second copy of the payments, stored by column in open Iceberg files, and follows every new payment. The bank, the card and all payments are invented.

> [!WARNING]
> **Demo scripts, not for production.** The passwords are simple and Postgres trusts every local connection. Test it in your own environment, at your own risk.

> [!IMPORTANT]
> **Mandatory: your own EDB token.** This use case uses the EDB extensions PGAA and PGFS, which Docker downloads from EDB's registry. You need your own EDB subscription token. No token is included here. Never commit or share yours.

## What you need

- Docker 28 or newer with Docker Compose, about 4 GB of free memory, and port 9001 free
- An EDB subscription token that gives access to `docker.enterprisedb.com/k8s`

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
docker compose exec postgres sh /steps/1-turn-on-the-copy.sh
docker compose exec postgres sh /steps/2-steal-the-card.sh
docker compose exec postgres sh /steps/3-hunt.sh
docker compose exec postgres sh /steps/4-block-the-card.sh
docker compose exec postgres sh /steps/5-limits.sh
```

| Step | What it does | What you should see |
|---|---|---|
| 1 | Turns on the copy with one table setting, `pgaa.replicate = true` | `rows_copied=3000000` on the first run, and equal totals on both sides |
| 2 | Adds five payments: one in Mumbai, four in Singapore | the five payments, read from the copy |
| 3 | Asks which cards paid in two countries within 10 minutes, on the table and on the copy | `cards_found=1`, card 1001, the same answer from both |
| 4 | Joins the history in the copy with the live customer, then blocks the card | `card_status=blocked` |
| 5 | Shows three limits: no primary key, `UPDATE` on the copy, a column added later | `limits_confirmed=3` |

Times depend on your machine.

## How this matches the post

[The post](https://raghavt.blog/finding-card-fraud-in-postgres-with-pgaa) explains each step and lets you type the SQL yourself. Here the same story is in scripts. Use one or the other, not both at once: they both need port 9001.

| Step in the post | Here |
|---|---|
| 1 to 4: token, files, start, create the data | `docker login` and `docker compose up -d --wait`. The data is created for you |
| 5: Turn on the copy | `1-turn-on-the-copy.sh` |
| 6: Steal the card | `2-steal-the-card.sh` |
| 7: Find it | `3-hunt.sh` |
| 8: See who it is, and block the card | `4-block-the-card.sh` |
| Not in the post | `5-limits.sh` |

## Look around

- SQL: `docker compose exec postgres psql -h 127.0.0.1 -U postgres bank`
- The Iceberg files: http://localhost:9001/browser/lake, user `demo`, password `demodemo`

## Clean up

This stops the containers and deletes their data:

```sh
docker compose down -v
```

To remove the saved EDB login as well: `docker logout docker.enterprisedb.com`

---
Copyright 2026 Raghavendra Rao. Scripts: [Apache 2.0](../LICENSE). Text: [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). See [NOTICE](../NOTICE).
