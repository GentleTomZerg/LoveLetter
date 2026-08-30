# Research: Building a Strong AI Opponent for Love Letter (AEG 2012, 16-card deck)

## Summary
Love Letter's 2-player game is effectively solved in practice: an exact dynamic-programming value table for every reachable 2-player state (~2.6M states) can be computed in ~13.5 s, and a counts-only "optimal" policy beats random play ~72% of rounds (Huibers 2016). The widely-agreed strategy core is simple — play the lower card, prefer Priest over Guard and Handmaid early, hold high cards for the endgame, Baron only when your other card is likely higher, never self-Prince with the Princess — and advanced play mostly consists of correct belief updates from public discards/play history (a Monty-Hall-style calculation worth ~5–10 round-win percentage points). For 3–4 players no exact solve exists (state space explodes), but belief-state inference (posteriors over hidden hands given counts and history) plus MCTS/determinization is cheap: exact per-opponent posteriors run in real time even in browser WASM, and ~1000s of playouts per move costs ~1 ms in unoptimized Java, so near-strong play in a few hundred ms on a server is easily practical. No published study directly A/B-tests "public-info-only vs clairvoyant peeking"; the documented evidence (history-aware beliefs beat counts-only strategies ~60/40 head-to-head; naive perfect-info determinization can even lose to random) suggests the honest-information ceiling is high and the penalty for correct public-info play is small.

---

## Findings

### 1. Published strategy analysis — what exists

- **Exact 2-player analysis (primary source)**: Jarno Huibers' Leiden bachelor thesis (2016) builds a bottom-up DP table `Chance[b1][b2][c][a1..a8][maid][known][p]` giving the win probability and best move for **every reachable 2-player configuration**: 2,604,215 non-zero entries, computed in **13.5 s** on 2016 hardware. The policy assumes the opponent also plays optimally from the same table; it uses exact probabilities `p_i/n` of each hidden card over remaining cards (opponent hand + deck + set-aside card). [Huibers thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
- **Head-to-head results (2-player, 1M games each, starting player wins shown)** — this is the best published win-rate data:
  | Row agent vs column | Random | MC | Strategic | DP |
  |---|---|---|---|---|
  | Random | 51.6% | 51.8% | 39.2% | 34.6% |
  | Monte Carlo | 52.6% | 53.1% | 36.2% | 36.3% |
  | Strategic | 71.8% | 70.9% | 54.6% | 50.9% |
  | Dynamic Programming | 72.4% | 65.7% | 61.9% | 56.9% |
  Takeaways: a simple "play the lowest card" strategic bot wins **~72% vs random**; a DP policy wins **~72% vs random**, **~62% vs the strategic bot**, and 56.9% when facing itself (first-player edge). Random play still wins ~28–30% of rounds vs strong opponents — the game is luck-dominated at round level. First-mover advantage: 52% random-vs-random, ~57% DP-vs-DP. [Huibers thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
- **Independent replication with Monte Carlo (5M iterations, 2-player)**: Mark Newheiser's "Love Letter Strategy: Analysis of the card game" implements a 5-tier strategy ladder (Random → Basic → Intermediate → Advanced → Bluffing). Reported singles: Basic beats Random **61.4%**; Bluffing beats Basic **59.6%**. Verdicts on common advice: "always play your lower card, play Priest over Guard" is backed by simulation; **Handmaid over some lower cards** has a small edge; and "optimizations past the basic rules only matter in around **6% of games**." [Mark My Words](https://markmywords.substack.com/p/love-letter-strategy-the-replication)
- **A 7-page paper ("Monte Carlo Tree Search for Love Letter")** compared advanced AIs against a rule-based agent (guess when you know; play low; guess the most-common remaining card) and found the advanced AIs **do not significantly outperform the rule-based agent** — "the game is stochastic and even simple deterministic approaches … can win in half of simulations." [ResearchGate, as summarized by Newheiser](https://markmywords.substack.com/p/love-letter-strategy-the-replication)
- The Huibers "optimal" DP agent was publicly fact-checked as **exploitable, not game-theoretically optimal**: it (1) learns nothing from opponent play history (relevant to Princess-Guess odds, see §5) and (2) makes deterministic, exploitable moves (guesses Baron with a low card, Priest with a high card). The thesis author conceded the "optimal" label. [Mark My Words + Appendix](https://markmywords.substack.com/p/love-letter-strategy-the-replication)

### 2. Widely-agreed strong strategy rules

Synthesized from the DP table, BGA community tips, and the simulation studies — the consensus core:

- **Play your lower card by default**; hold the higher card for endgame strength. Exceptions: **Priest over Guard; Handmaid often beats even a higher draw** (protects you; especially valuable when holding the Princess or late in the round). Huibers' DP table confirms: for most starting hands the lowest card is optimal (e.g., 1,1 → play Guard; 1,8 → play Guard; 2,7 → play Priest; 3,7 → Baron). [Huibers Table 4](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
- **Guard**: never guess a card you can see in discards or your own hand; guess from cards with 2 copies remaining (Priest/Baron/Handmaid/Prince) before singletons; avoid guessing Guard. Late game, weight the odds toward **Princess/King** using history (see §5). A failed opponent Guard guess narrows their hand. Guard is the standard opening play. [Mark My Words](https://markmywords.substack.com/p/love-letter-strategy-the-replication); [BGA Tips](https://en.doc.boardgamearena.com/Tips_loveletter); [King Panda](https://www.kingpandagames.com/love-letter-strategy/)
- **Baron**: play when your other card beats the median remaining card. DrDisc101's static opening-hand math: with a 1–2 other card a Baron is a bad play (lose more than half), at 3 it is roughly a coin flip, at 4 it is ~even/debatable, at 5+ it usually eliminates someone. Important caveat: a won Baron **reveals your card's range** to everyone (beat a 6 → you hold 7/8), which makes opponents Prince/Guard you. [DrDisc101](https://drdisc101.wordpress.com/2016/03/09/game-analysis-love-letter/); [BGA Tips](https://en.doc.boardgamearena.com/Tips_loveletter)
- **Prince**: prefer targeting opponents (self-target only when forced, e.g., Handmaid protection or as a strategic redraw). Self-Prince while holding the Princess is suicide. [Huibers strategic player](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf); [BGA Tips](https://en.doc.boardgamearena.com/Tips_loveletter)
- **King**: mostly an endgame play to seize a high card; early King leaks your new hand and rarely pays off. Princess+King is a forced bad trade; playing the King *while* holding the Princess (to give it away) is a recognized line. [BGA Tips](https://en.doc.boardgamearena.com/Tips_loveletter)
- **Countess**: play when forced (with Prince/King); voluntarily playing her when not forced is a classic deception line (signals Prince/King/Princess to opponents, which you can exploit or be exploited by). [BGA Tips](https://en.doc.boardgamearena.com/Tips_loveletter)
- **Princess**: never play/discard it; protect it with Handmaid; when holding Princess, Guarding "Prince" defends against forced discard. Princess + Baron is a guaranteed kill. [BGA Tips](https://en.doc.boardgamearena.com/Tips_loveletter); [DrDisc101](https://drdisc101.wordpress.com/2016/03/09/game-analysis-love-letter/)
- **Multi-player specifics**: target the player closest to winning the match (favor-token leader) even if it costs you the round; Baron/Guard choices leak your own hand, so weigh targeting vs information; play is otherwise per-card odds. ["Decision Making in Love Letter"](https://raiseyourgame.com/2024/07/23/decision-making-in-love-letter/)
- Choice statistics: ~42.5% of random 2-card hands give **no real choice** (forced plays / only legal move) — good news for bots: many turns are scripted. [DrDisc101](https://drdisc101.wordpress.com/2016/03/09/game-analysis-love-letter/)

### 3. Open-source bot implementations — categorized

- **Hand-written heuristics (rule-based)**:
  - Huibers' *Strategic Player* — "always play lowest card; use knowledge to take immediate wins" (71.8% vs random). [thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
  - *GodV1* (Drewbi/LoveLetter-AI, UWA CITS3001) — lowest legal card + card counting on unplayed cards; reported 50–60% win rate vs random agents. [GitHub](https://github.com/Drewbi/LoveLetter-AI)
  - *brucehow/loveletter* — Java agent with a knowledge-base approach (tracks known/unknown cards). [GitHub](https://github.com/brucehow/loveletter)
  - Newheiser's Basic/Intermediate/Advanced/Bluffing ladder — documented 2-player Monte Carlo win rates. [Mark My Words](https://markmywords.substack.com/p/love-letter-strategy-the-replication)
- **Exact DP / expectimax**:
  - Huibers' DP agent — exact 2-player value table, 13.5 s to build, beats everything tested (see §1). [thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
  - *jackie-scholl/love-letter-AI* includes an `Expectiminimaxer` player alongside MCTS and CFR. [GitHub](https://github.com/jackie-scholl/love-letter-AI)
- **Information-set Monte Carlo / determinization**:
  - Huibers' Monte Carlo player — "basic MCTS": 1000 playouts per candidate card (and per Guard guess / Prince target), rollouts vs random; only 52.6% vs random and loses to the Strategic bot — "the simulated games are played randomly, so it doesn't do much better than random." [thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
  - *GodV2* (Drewbi/LoveLetter-AI) — MCTS over sampled states; **0–11% vs random unless search params tuned**, because sampled hidden states carried "significant error" — a cautionary datapoint that bad determinization can be worse than a plain heuristic. [GitHub](https://github.com/Drewbi/LoveLetter-AI)
  - *jackie-scholl/love-letter-AI* — discusses determinization ("averaging over clairvoyance" bias) vs IS-MCTS (ignores belief distributions), chose **Counterfactual Regret Minimization**; achieved **exploitability <5% on a 4-card reduced 2p game (2 h compute on a research server)** and precise Nash equilibria for several reduced versions up to 7 cards; the full 16-card 2p game was **not** completed ("significant additional compute time" needed). Author suspects determinization "might not actually be that bad in this case." [GitHub](https://github.com/jackie-scholl/love-letter-AI)
  - The 7-page conference paper "Monte Carlo Tree Search for Love Letter" — advanced MCTS variants vs rule-based agent, conclusion of statistical parity (see §1). [ResearchGate](https://www.researchgate.net/publication/327679828_Monte_Carlo_Tree_Search_for_Love_Letter)
- **Neural / RL**:
  - *user01/love-letter* — A3C (async actor-critic) trained 4-player; published a full agent-vs-agent win-rate heatmap (random baseline 25% at 4p). [GitHub](https://github.com/user01/love-letter)
  - *stellentus/love-letter-ai* (Go) — Monte Carlo and Sarsa(λ) for 2-player. [GitHub](https://github.com/stellentus/love-letter-ai)
  - *kronion/gym-love-letter* + *kronion/love-letter-playground* — OpenAI-gym multi-agent env, PPO (Stable-Baselines3) training, pre-trained agent zoo. [GitHub](https://github.com/kronion/gym-love-letter); [GitHub](https://github.com/kronion/love-letter-playground)
  - *VSAnimator/love_letter* — LLM (ReAct) agents; proof-of-concept, not a strong-bot claim. [GitHub](https://github.com/VSAnimator/love_letter)
- **Belief-state tools (not bots, but directly relevant)**: *Colin Woodbury's Love Letter Tracker* (Rust→WASM) computes each opponent's exact per-card posterior after every play, persisting knowledge across turns — an existence proof that exact belief inference is interactive-speed. [fosskers.ca](https://www.fosskers.ca/en/blog/love-letter)

**Reported strength summary**: rule-based lowest-card + counting ≈ 60–72% vs random (2p); exact DP ≈ 72% vs random and ~62% vs strategic (2p); history-aware beliefs worth another ~5–10pp; naive MCTS/determinization can be *worse* than heuristics; RL results exist but no strong published ELO/win-rate vs humans.

### 4. Feasibility of belief-state reasoning + lookahead (2/3/4 players)

Deck at round start (16-card original): 2p ≈ 10 cards (3 face-up, 1 hole, 2 dealt), 3p ≈ 12, 4p ≈ 11; max round length ≤ 11 turns; decision branching at a turn is 2 (choice of card) plus up to 7 Guard guesses / 1–3 targets. [Party Hat Potato](http://www.partyhatpotato.com/blog/2017/3/love-letter-decision-tree.html)

- **2-player**: exact near-optimal play is *trivially practical*. The complete value table for every reachable state took **13.5 s** to compute once (2.6M states), and per-move table lookups are sub-millisecond. Alternatively, exact per-move expectimax over hidden-card probabilities `p_i/n` is tiny (the belief is a distribution over hidden-card multisets, collapseable by symmetry). [Huibers thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
- **3-player**: no exact table published; Huibers notes the configuration count "makes a huge increase" with 3 players (more hands, plus target choice). But per-move reasoning is still small: the belief state is a joint posterior over the 2 other hands + deck order + hole — a multinomial over one count vector (~8 ranks, ≤ ~14 hidden cards); exact marginals via DP over counts, or importance/rejection sampling, is milliseconds. Lookahead ≤ ~11 ply with mean branching ~2–4 (6 if Guard) — a perfect-information subgame is thousands of states, not millions. [Huibers thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf)
- **4-player**: the full *perfect-information* round tree is huge — Party Hat Potato counted 42,083,981 nodes at depth 14 (before the 4th turn) and estimated ~1.1×10^15 full-round paths; full-tree enumeration is infeasible (≈7,700 years with their script). But you do not need it: belief + sampled determinizations + shallow MCTS/expectimax is the standard recipe, and the tree *per determinization* is small. [Party Hat Potato](http://www.partyhatpotato.com/blog/2017/3/love-letter-decision-tree.html)
- **Measured costs**: Huibers' basic MCTS (≥2000 playouts per move incl. all Guard guesses) played 1M games in 181 min ≈ **~1 ms per move** in unoptimized Java — i.e., hundreds of moves/sec with this budget; modern implementations (compiled, or Rust/WASM like the Love Letter Tracker) are far faster. A few hundred ms on a typical server buys thousands–tens of thousands of playouts, or exact belief + expectimax pruning several plies deep — comfortably enough for a strong 3–4p bot. [Huibers thesis](https://theses.liacs.nl/pdf/Jarno-Huibers.pdf); [fosskers.ca](https://www.fosskers.ca/en/blog/love-letter)
- **Verdict**: 2p can be exact-and-instant; 3p/4p near-optimal play with belief-state posteriors (counts + play-history weighting) + MCTS/determinization is practical in a few hundred ms on a server. The main engineering risk is not compute but **correct belief weighting** — naive uniform-over-remaining-card sampling loses badly (GodV2: 0–11% vs random). [Drewbi/LoveLetter-AI](https://github.com/Drewbi/LoveLetter-AI)

### 5. Honest-information constraint (public info only vs peeking)

- **No direct published A/B of "honest vs clairvoyant" exists** — this is a genuine gap. What *is* documented:
  - History-aware belief weighting is the key missing ingredient in counts-only play: Newheiser's AdvancedPlayer adds a Monty-Hall-style computation — `P(opponent holds Princess) = (cards they've drawn so far) / (drawn + cards remaining)` — because cards that passed through a hand without being played can't be the Princess. An AI with play history "can outperform one that does not, even without assumptions about the opponent's strategy" (this is the concrete exploit in the Huibers DP agent, which is counts-only). Head-to-head, Bluffing beats Basic 59.6% (2p), and the "advanced vs basic" edge is concentrated in the ~6% of games where such refinements matter. [Mark My Words](https://markmywords.substack.com/p/love-letter-strategy-the-replication)
  - CFR treats information properly (implicit belief distributions over hidden states) with exploitability bounds, versus determinization's documented "averaging over clairvoyance" bias; the author's judgment is that for Love Letter the determinization penalty is probably small. [jackie-scholl/love-letter-AI](https://github.com/jackie-scholl/love-letter-AI)
  - Mal-handled hidden information is worse than no information: GodV2's flawed state-sampling MCTS scored 0–11% vs random. [Drewbi/LoveLetter-AI](https://github.com/Drewbi/LoveLetter-AI)
- **Expected magnitude (estimate, not measured)**: rounds are short; hands are repeatedly forced or revealed (Princess forces play, Countess forces play, Princes force discards, Barons reveal); and ~42% of hands are forced plays. So the value of *peeking* is bounded — the honest bot with exact counts + history-weighted posteriors should capture most of a clairvoyant oracle's value. Best evidence for the ceiling: advanced-vs-basic strategy gaps of ~5–10 round-win pp (2p), and a rule-based agent reaching 71.8% of the exact-DP's 72.4% vs random. For a match (first-to-N rounds) margins compound, so even a few pp is worth having.
- **Recommended honest design** (for the robot-brain build): exact public belief = multinomial posterior `P(hidden slots | counts, own hand, public discards)`; weight by play history (Monty-Hall factors: cards that passed through each hand); Guard guesses and Baron/Prince targets maximize posterior-weighted win probability; opponents play "reasonable" policies (learned or assumed), which the belief update can exploit; avoid fully deterministic tie-breaking (opponents can read you). Randomizing among near-equal moves is cheap insurance against exploitation.

---

## Sources

**Kept:**
- Jarno Huibers, "AI Agents for the Card Game Love Letter" (Leiden LIACS bachelor thesis, 2016) — only published exact (DP) 2-player solution + full strategy-vs-strategy win-rate tables + compute times. Primary source for findings 1, 3, 4. https://theses.liacs.nl/pdf/Jarno-Huibers.pdf
- Mark Newheiser, "Love Letter Strategy: Analysis of the card game" (substack, with Huibers' reply in appendix) — independent 5M-iteration Monte Carlo confirmation of strategy rules, Monty-Hall belief formula, and critique/exploitability analysis of the DP agent. https://markmywords.substack.com/p/love-letter-strategy-the-replication
- Party Hat Potato, "The Love Letter Decision Tree" — 4-player tree-size measurements (42M nodes at depth 14; ~10^15 paths) used for feasibility bounds. http://www.partyhatpotato.com/blog/2017/3/love-letter-decision-tree.html
- jackie-scholl/love-letter-AI (GitHub, CFR + MCTS discussion, exploitability results on reduced games). https://github.com/jackie-scholl/love-letter-AI
- Drewbi/LoveLetter-AI (GitHub) — concrete heuristic (GodV1: 50–60% vs random) and MCTS (GodV2: 0–11%) strength reports. https://github.com/Drewbi/LoveLetter-AI
- Board Game Arena, "Tips loveletter" — community-agreed per-card strategy + worked posterior-probability example for 4p. https://en.doc.boardgamearena.com/Tips_loveletter
- DrDisc101, "Game Analysis: Love Letter" — static probability tables (hand-choice rates ~42.5% forced; Baron win prob by card). https://drdisc101.wordpress.com/2016/03/09/game-analysis-love-letter/
- "Decision Making in Love Letter" (raiseyourgame.com, 2024) — 4-player dynamics, token-leader targeting, exploitative play. https://raiseyourgame.com/2024/07/23/decision-making-in-love-letter/
- Colin Woodbury, "The Love Letter Tracker" — exact per-opponent belief computation in browser WASM (feasibility evidence + posterior mechanics). https://www.fosskers.ca/en/blog/love-letter
- user01/love-letter (GitHub, A3C 4-player with win-rate heatmap); kronion/gym-love-letter & kronion/love-letter-playground (PPO/RL env + agent zoo); stellentus/love-letter-ai (MC + Sarsa); brucehow/loveletter; VSAnimator/love_letter — RL/heuristic implementations catalog. https://github.com/user01/love-letter · https://github.com/kronion/gym-love-letter · https://github.com/kronion/love-letter-playground · https://github.com/stellentus/love-letter-ai · https://github.com/brucehow/loveletter · https://github.com/VSAnimator/love_letter

**Dropped:**
- King Panda Games "Love Letter Strategy" (21-card/Guard-heavy variant advice) — targets the 21-card printing, not the 16-card deck; SEO-heavy. (One useful rule-of-thumb kept: never guess a card you can see.)
- whatsericplaying.com review — no quantitative strategy content.
- simran-awadia/love-letter-countdown-extension — UI counter, no AI info.
- MultiTree MCTS in Tabletop Games / Fingerprinting Tabletop Games PDFs — plausibly contain Love Letter benchmarks but PDF extraction failed and results couldn't be verified; cited only indirectly.
- eprints.soton "emotive layer" paper — about frustration modeling, not strength.
- Liar's-dice / bridge determinization papers — background only, not Love Letter-specific.

---

## Gaps
- **No published honest-vs-clairvoyant (peek) A/B win-rate** for any player count. Best available proxies: history-aware vs counts-only strategy gaps (~5–10 pp, 2p) and CFR's exploitability-bounded play. A small self-run experiment (same bot + oracle mode) would close this, and is the recommended next step: train the belief bot, then give it true hidden hands and measure the delta.
- **3-player and 4-player quantitative data are thin**: no exact 3p/4p solve or strong-bot head-to-head tables beyond 4p random-baseline RL heatmaps (user01) and the 7-page MCTS parity paper (abstract-level). The parity result (advanced vs rule-based) is itself a signal that 3–4p strength differences need large sample counts to measure.
- **Match-level (first-to-N tokens) strategy** is only covered qualitatively (target the leader) — no published simulations weigh round-win vs match-win tradeoffs.
- Runtimes cited are from unoptimized 2016 Java; modern budgets (ms/playout, WASM/JIT) should be treated as strictly better.

---

## Suggested next steps
1. Validate the 2-player DP table claims by re-implementing the small value-iteration (expectimax) solver; 13.5 s / 2.6M states is reproducible with memoization over (b1,b2,counts,known,maid).
2. Build the public-info belief engine first (multinomial posterior + Monty-Hall history weights); unit-test it against the fosskers tracker outputs.
3. Baseline bots: random, lowest-card+counts heuristic (target ≈71.8% vs random at 2p), then add belief-weighted Guard/Baron/Prince decisions and randomized tie-breaking.
4. For 3–4p, layered policy: exact short-horizon expectimax on the belief (cheap because hands ≤ 2 cards) + MCTS rollouts with opponent-policy models; measure the honest-vs-peek delta as a follow-up experiment.