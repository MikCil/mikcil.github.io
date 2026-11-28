---
title: MinervaE - A 20B Italian LLM Pre-trained from Scratch
date: 2026-11-25
links:
  - type: site
    url: https://minerva-ai.org/en
  - name: ChatMinerva
    url: https://chatminerva.org/
tags:
  - LLMs
  - Pre-training
  - Italian
  - Sapienza NLP
  - Minerva
---

MinervaE is a 20-billion-parameter language model pre-trained from scratch by the Sapienza NLP group, led by Roberto Navigli, in collaboration with FAIR and Babelscape. It is in preview on the free ChatMinerva assistant while training continues, and the base and instruction-tuned models will be released on Hugging Face.

<!--more-->

MinervaE follows Minerva, the 2024 family of models (350M to 7B parameters) that were the first LLMs pre-trained from scratch in Italian. It is a Mixture of Experts model with about 3 billion parameters active per token, trained on 8.5 trillion tokens in all European languages with a focus on Italian. It has a 128,000-token vocabulary designed for Italian morphology and a 64,000-token context window, to be extended to 128,000. It can reason through intermediate steps before answering, which improves its results on maths, code and complex questions.

In the group's evaluations, MinervaE outperforms Gemma 4 26B and GPT-OSS 20B on Italian culture, and ranks at the top among European open models with comparable training data and inference cost, on both text and multimodal tasks. The model was trained on the Leonardo supercomputer at CINECA. More details are in [this blog post](/post/minervae/).
