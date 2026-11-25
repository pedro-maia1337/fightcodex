# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack
Astro + Tailwind CSS, with GSAP (ScrollTrigger) for scroll animation. Static output, deployable directly on Vercel or Cloudflare Pages. The user's stated preference; no existing React/Next project to reuse.

## Users
Computer Science students learning data structures and algorithms (confirmed). They know the course material is abstract and hard to visualize, and many also play games. Language: Brazilian Portuguese (pt-BR).

## Product Purpose
FightCodex is an educational 2D action-platformer with boss fights, built with Flutter + Flame as an interdisciplinary project (TI4) at PUC Minas. Each phase teaches one data structure and has its own biome and boss; a central hub ("O Repositório", the PUC campus) holds NPC teachers with lessons and quizzes. This site is the game's promotional landing page. Success: visitors download the demo.

## Positioning
The bosses run code. The Sentinela do Fluxo shows each attack as a program in an on-screen Terminal, with variables in a Memória panel; the Cartógrafo Perdido teleports in BFS/DFS/Dijkstra order shown in the HUD. A player who reads the code knows where to stand before the visual warning. Learning the data structure is the winning strategy, not a quiz bolted onto a game.

## Operating Context
- Phases: Lógica de Programação (boss: Sentinela do Fluxo, three acts: if/else, for, while), Lista Encadeada (O Vagoneiro), Grafos (O Cartógrafo Perdido), Árvore Binária (boss not yet named).
- Playable heroes: three (hero, cavaleiro, guardiã).
- Progression (checked in the game code, 2026-11-25): the first boss (Sentinela) is open from the start, with no quiz required. A period medal ("Nº Período Concluído") needs that phase's boss beaten and a score of 6 or more on the professor's quiz. The local code still gates later phases behind the previous boss and quiz unless the build sets UNLOCK_ALL; the user reports bosses are now open directly. The site claims only that the Sentinela is open and that the quiz closes the period.
- Controls: WASD/arrows to move, Space to jump (double jump), J attack, C dash, E interact, Tab map, Q achievements, Esc settings. Touch controls on mobile.
- Runs on Windows and Android; the Lógica arena also runs on the web.
- Local SQLite progress plus a Spring Boot API for account sync.

## Capabilities and Constraints
- Content in pt-BR.
- Primary CTA: download the demo. No real link exists yet: use a clearly marked default link (`#download`, configurable in one place) until the team provides one.
- No platform or social icons exist: write platform names in type for now; icons will be produced later.
- Game source lives at `~/Documentos/plmg-cc-2026-2-ti4-plug-cc-2026-2-ti4-group-14` and must never be modified; assets are copied into this site.

## Brand Commitments
- Name: **FightCodex** (not "DataQuest", which appears in an old internal doc).
- The visual identity is the game's own pixel art: the campus title screen at sunset, gothic-fantasy biomes, cyan code runes, gold HUD. The in-game hub is not a night scene; do not describe it as one.
- The game's font is Press Start 2P.
- The real NPCs (PUC Minas teachers and students, by name and likeness) and the PUC Minas logo in the art may be shown on the site (confirmed by the user).

## Evidence on Hand
- Art: menu parallax layers, phase backgrounds, hero portraits and sprite sheets, boss sprites, effects, achievement medals, UI frames (game repo `Codigo/Game/assets/`).
- Gameplay footage: no recorded video or trailer exists. Frames are rendered from the game's own engine through its snapshot tool (run on a copy of the repo).
- Game design docs: `Codigo/Game/docs/phases/*`.
- Team: Gabriel Evangelista Massara, Gabriel Egídio Santos Beloni, Pedro Henrique Cardoso Maia, Thiago Aurélio Nunes Martins, Gabriel Ferreira Pereira. Advisors: Cristiano Neves Rodrigues, Ilo Amy Saldanha Rivero, Pedro Henrique Ramos Costa, Rosilane Ribeiro da Mota.
- No reviews, press, player counts, ratings, or release date exist. Never fabricate them.

## Product Principles
- Show the code fighting back: the boss-runs-code mechanism is the proof, so demonstrate it.
- The game's own art carries the page; nothing generic stands in for it.
- One action per moment: download the demo.
- Talk like a student who has played it, not like a marketing department.
- Claim only what the build supports.

## Accessibility & Inclusion
No specific standard was set. Respect `prefers-reduced-motion`, keep body text readable (Press Start 2P only for display), meet WCAG AA contrast, and keep the page keyboard-reachable.
