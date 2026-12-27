# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""Download the models from Hugging Face. Each is pinned to one version (a commit), so everyone gets the same file."""
from pathlib import Path
from huggingface_hub import hf_hub_download

FILES = [
    ("unsloth/Qwen3.5-4B-GGUF", "e87f176479d0855a907a41277aca2f8ee7a09523", ["Qwen3.5-4B-Q4_K_M.gguf"], "models"),
    ("CompendiumLabs/bge-small-en-v1.5-gguf", "d32f8c040ea3b516330eeb75b72bcc2d3a780ab7", ["bge-small-en-v1.5-f16.gguf"], "models"),
    ("gpustack/bge-reranker-v2-m3-GGUF", "3093af03b1a635e67b084b1d8c03c5f5e020fd05", ["bge-reranker-v2-m3-Q4_K_M.gguf"], "models"),
    ("Qdrant/clip-ViT-B-32-vision", "e0c24ed0fa57fa3e4f97f30de74c51d944036ace", ["model.onnx", "config.json", "preprocessor_config.json"], "models/clip"),
]
for repo, commit, names, folder in FILES:
    for name in names:
        path = Path(hf_hub_download(repo, name, revision=commit, local_dir=f"/work/{folder}"))
        print(f"{path.name:32} {path.stat().st_size / 1e6:7.0f} MB")
