# Love Letter — Godot Desktop Client · Tour video cue sheet

- **Music-only master:** `demo/love-letter-godot-tour.mp4`
- **中文配音版:** `demo/love-letter-godot-tour-voiceover-zh.mp4`
- **English voice-over:** `demo/love-letter-godot-tour-voiceover-en.mp4`
- **Length:** 2:25 · 1920×1080 · 30 fps · stereo AAC
- **Audio bed:** CC0 *Minstrel Dance* theme from the client, plus four game stings
  (Guard verdict ×2, Bolt eliminated, round won). No voice-over is included.
- **Prompter / 提词器:** run `node demo/serve.mjs`, then open `http://localhost:8000/demo/teleprompter.html` (source: `demo/teleprompter.html`). It plays the video in sync with the timed script (EN / 中文), can scroll automatically, and can record your microphone to a downloadable audio file.
- **How it was captured:** a real server + real Godot client driven through the live
  UI (`scripts/demo/godot_demo_autopilot.gd`). Gameplay is shown in the client's
  **Slow (0.6×)** narration setting; jump cuts skip the robot waiting.

## Timeline / narration cues

| Time | On screen | Notes you can speak to |
|---|---|---|
| 0:00–0:04 | Title card | “Love Letter — Godot desktop client, a short feature tour.” |
| 0:04–0:19 | **Home Foyer** — rose hero, name entry, 2/3/4 seat picker, live open tables, room-code plaque, language & Settings links | Name typed as “Tom”, 4 seats chosen; an open table (“Mira”, 1/3) is listed from the room directory; room-code entry shown. |
| 0:19–0:31 | **Settings sheet** — server URL, Reduce motion, narration speed, Music, Sound effects, Language | Narration speed switched to **Slow**; UI flips to **中文** and back to EN; server URL shown (`ws://localhost:3001/ws`). |
| 0:31–0:41 | **Lobby** — room code `RNFH`, 4 seat preview, Copy code / Copy invite link, Start with robots | Code and invite-link copy buttons flash “Copied!”; “Start with robots” fills the other three seats and deals. |
| 0:41–0:54 | **Round 1 opens** — deal, your turn, you play King, pick a target, hands trade | Card moment for King; “You traded hands with Ada”. |
| 0:54–1:00 | **Chronicle & Chat drawer** — story log, Chat tab, send “Good luck!”, drawer closes | Non-modal right-hand ledger; chat closes cleanly and the table continues. |
| 1:00–1:03 | Ada plays Priest and peeks at your hand | Card moment at your seat. |
| 1:04–1:06 | Bolt plays Handmaid — “Bolt is protected” | Handmaid protection moment. |
| 1:06–1:24 | Nova’s Guard misses you → you draw Guard → tap Ada → choose the rank from the card fan → “You accuse Ada of the Baron?” → **Ada is out** | The full Guard flow: tap-the-seat target, fanned accusation, verdict at the seat. |
| 1:24–1:28 | Bolt plays Prince on himself, discards Princess → **Bolt is out** | Prince discard/elimination moment. |
| 1:28–1:41 | Your second Guard: target Nova, guess Baron → “No — Nova didn’t have the Baron” | A Guard miss with the same fan interaction. |
| 1:41–1:57 | Round 1 finale: you reveal Handmaid, Nova reveals Baron → **You won the round (highest hand)** → Round 2 deal → you Guard Ada of the Priest (miss) | Round 1 goes to Tom on the deck-empty showdown; tokens update; Round 2 begins. |
| 1:57–2:00 | Ada plays King and trades hands with you | King swap moment. |
| 2:00–2:05 | Bolt’s Guard accuses you of the Priest → miss | Verdict at your seat. |
| 2:05–2:15 | Nova’s Guard misses you → you draw Handmaid, play it on yourself → **You are protected** | Handmaid self-protection glow. |
| 2:15–2:19 | Ada’s Guard accuses Bolt of the Prince → miss; fade | Final highlight beat. |
| 2:19–2:25 | Outro card — Love Letter · Godot Desktop Client · `npm run godot:dev` | Close with how to launch it (or your own CTA). |

## Launching the client for a re-shoot

```bash
npm run dev:server   # server on :3001
npm run godot:dev    # or: npm run godot (client only)
```

The demo driver lives at `scripts/demo/godot_demo_autopilot.gd`; it waits for
`/tmp/loveletter_demo_go` before starting and writes timestamp markers to
`/tmp/loveletter_demo_markers.json`.
