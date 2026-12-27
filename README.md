<p>
<a href="https://raghavt.blog">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/trraghav/trraghav/main/assets/banner-dark.png">
  <img src="https://raw.githubusercontent.com/trraghav/trraghav/main/assets/banner-light.png" width="100%" alt="Databases in my roots, AI in my craft. Raghav. Postgres since 2009, databases since 2000.">
</picture>
</a>
</p>

# raghavt-labwork

Scripts and steps from my blog posts at [raghavt.blog](https://raghavt.blog) and my videos on [YouTube](https://www.youtube.com/@GroundTruthWithRaghav). Each folder is one use case that you can run yourself with Docker.

<a href="https://raghavt.blog"><img src="https://raw.githubusercontent.com/trraghav/trraghav/main/assets/btn-blog.png" height="44" alt="Read the blog"></a>&nbsp;
<a href="https://www.youtube.com/@GroundTruthWithRaghav"><img src="https://raw.githubusercontent.com/trraghav/trraghav/main/assets/btn-youtube.png" height="44" alt="Watch on YouTube"></a>&nbsp;
<a href="https://raghavt.blog/support"><img src="https://raw.githubusercontent.com/trraghav/trraghav/main/assets/btn-support.png" height="44" alt="Support my work"></a>

> [!WARNING]
> **Demo scripts, not for production.** They show how something works, with invented data, simple passwords and laptop settings. Test them in your own environment, at your own risk. There is no warranty or support.

## Use cases

| Use case | What it shows | Post | Video | EDB token |
|---|---|---|---|---|
| [fraud-investigation](fraud-investigation/) | Find card fraud in Postgres with EDB Analytics Accelerator (PGAA) | [Read](https://raghavt.blog/finding-card-fraud-in-postgres-with-pgaa) | [Watch](https://www.youtube.com/watch?v=YfxSHpcsWTY) | **Mandatory** |
| [fraud-agent](fraud-agent/) | An AI agent inside Postgres investigates a blocked card, with EDB Agent Factory (AIDB) | [Read](https://raghavt.blog/turn-postgres-into-an-ai-fraud-analyst-with-edb-extensions) | [Watch](https://www.youtube.com/watch?v=Am13gAejTKw) | **Mandatory** |
| [five-rags](five-rags/) | The five types of RAG in Postgres (vector, hybrid, graph, agentic, multimodal), in open source and with EDB | [Read](https://raghavt.blog/5-types-of-rag-in-postgres-explained-simply-open-source-and-edb) | [Watch](https://www.youtube.com/watch?v=ResIivl391k) | Only for the EDB part |
| [edb-rag-assistant](edb-rag-assistant/) | Why RAG gives old answers after a PDF changes, the fix, and four types of RAG in EDB Postgres (AIDB) | [Read](https://raghavt.blog/your-ai-is-reading-yesterdays-manual-4-types-of-rag-in-edb-postgres) | [Watch](https://www.youtube.com/watch?v=CsedM-BT3K0) | **Mandatory** |

## Download

```sh
git clone https://github.com/trraghav/raghavt-labwork.git
```

Or choose **Code > Download ZIP** at the top of this page. Then follow the README in the folder of the use case.

## EDB token

Use cases marked **Mandatory**, and the EDB part of five-rags, use EDB extensions, which Docker downloads from EDB's registry. You need your own EDB subscription token. This repository contains no token. Never commit or share yours.

## Copyright and license

Copyright 2026 Raghavendra Rao.

- Scripts, SQL and configuration: [Apache License 2.0](LICENSE). You may use and change them; keep the copyright notice.
- README text and diagrams: [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/).
- My photo, logo, banner and buttons shown on this page: all rights reserved.
- EDB software and other container images keep their own licenses. See [NOTICE](NOTICE).
