---
title: "MinervaE, our 20B Italian LLM, is now in preview"
summary: "MinervaE, the 20-billion-parameter LLM pre-trained from scratch by the Sapienza NLP group, is available in preview on ChatMinerva and will soon be released on Hugging Face."
date: 2026-11-28
authors:
  - admin
tags:
  - LLMs
  - Pre-training
  - Italian
  - Sapienza NLP
  - Minerva
image:
  caption: "Image credit: [Minerva](https://minerva-ai.org/en)"
projects: ["minervae"]
---

MinervaE is out! It is the new LLM that my research group, [Sapienza NLP](https://nlp.uniroma1.it/), pre-trained from scratch, and since 25 November you can try it on [ChatMinerva](https://chatminerva.org/), our free AI assistant (you only need to sign in). This is a preview, because we are still training the model: the base and instruction-tuned versions will be released on Hugging Face soon, together with documentation on the data and the training process.

MinervaE grows out of Minerva, the family of models the group released in 2024. Those were the first LLMs pre-trained from scratch in Italian, ranging from 350 million to 7 billion parameters and trained on Italian and English data in roughly equal parts. The new model is a lot bigger. It has 20 billion parameters in a Mixture of Experts architecture, so only about 3 billion of them are active for each token, which keeps it cheap to run. It was trained on 8.5 trillion tokens, more than three times the data used for Minerva 7B, in all European languages, with Italian as the main focus; its vocabulary went from about 51,000 to 128,000 tokens and was built with Italian morphology in mind. The context window is 64,000 tokens, double that of the previous version, and an extension to 128,000 is in the works.

It is also the first Minerva model that reasons: before answering, it breaks a problem down into intermediate steps, which helps on maths, code and complex questions. In our evaluations, it knows Italian culture better than open models of similar size such as Gemma 4 26B and GPT-OSS 20B, and it ranks at the top among European open models trained with a comparable amount of data and inference cost, on both text and multimodal tasks.

The project is led by Roberto Navigli and involves about 20 PhD students and researchers. It was developed in collaboration with [FAIR](https://fondazione-fair.it/) and trained on the Leonardo supercomputer at CINECA, in Bologna. [Babelscape](https://babelscape.com/), the Sapienza spin-off, is now developing it further for public administration, healthcare, education and other sectors. A large part of the motivation is practical: Italy and Europe should be able to build and run their own open models instead of relying only on American and Chinese ones.

The release has been covered by several Italian newspapers and TV news programmes, including [ANSA](https://www.ansa.it/canale_tecnologia/notizie/future_tech/2026/11/25/e-online-minervae-lia-italiana-che-ragiona-e-sfida-i-modelli-stranieri_c4e838f1-a5c9-4fe5-b494-0b319dfb338d.html), [Adnkronos](https://www.adnkronos.com/economia/minarvae-la-nuova-ai-italiana-da-20-mld-di-parametri-non-dobbiamo-cedere-a-usa-e-cina_g7V6VKrTYuc8Y43IIOQ8X), [RAI](https://www.rainews.it/tgr/piemonte/video/2026/11/minervae-intelligenza-artificiale-sapienza-4f166ee1-cdd0-45d4-a4f3-92616484b1dd.html), [La Stampa](https://www.lastampa.it/tech/2026/11/26/news/minervae_arriva_l_intelligenza_artificiale_italiana_che_ragiona_prima_di_rispondere-15810319/amp/) and [Il Messaggero](https://www.ilmessaggero.it/tecnologia/news/minervae_ia_italiana_come_funziona_costo_gratis-9912342.html).

Since it is a preview, the model will still make mistakes, and feedback is very welcome. More releases will follow in the coming weeks. Congratulations to everyone in the team!

![The Minerva banner, with the Sapienza and Babelscape logos](minerva-banner.jpg "Image credit: [Minerva](https://minerva-ai.org/en)")
