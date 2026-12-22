# Muber issue tracker

Live issues only, one row per issue. An issue leaves this file when the user
confirms it resolved: durable facts move to `KNOWLEDGE.md`, shipped behavior
to `CHANGELOG.md`, and the full record stays in git history. The
`muber-issues` skill (`.agents/skills/muber-issues/SKILL.md`) carries the
method; ticket ids are sequential and never reused.

Next ticket id: MUB-59

| Id | Kind | Title | Status | Spec | Notes |
| --- | --- | --- | --- | --- | --- |
| MUB-1 | design | never-visible not-found lines | awaiting confirmation | KNOWLEDGE.md | Implemented (beta.14); root cause and fix documented in KNOWLEDGE.md. Outstanding: a session where a not-found whisper actually sends (the 2026-12-19 and 2026-12-22 attempts sent none or failed to send). |
| MUB-4 | bug | beacon traffic keeps riding logged-out riders | awaiting confirmation | MUB-4-rider-beacons.md | Implemented per spec and tested offline. Outstanding: in-game proof needs an online provider and a whisper-capable rider (client B is a trial); VERIFICATION.md section 6. |
| MUB-8 | feature | Find a Portal tab | awaiting confirmation | MUB-8-find-a-portal-tab.md | Implemented in 0.13.0-beta.1 per spec; playtest confirmed the empty state, filter row and Scan. Outstanding: provider rows need a provider on the test client; VERIFICATION.md section 4. |
| MUB-9 | feature | My Portals tab (Mages) | awaiting confirmation | MUB-9-my-portals-tab.md | Implemented in 0.13.0-beta.1 per spec; playtest confirmed the grey unlearned rows. Outstanding: the offer flow needs a learned portal; VERIFICATION.md section 3. |
| MUB-23 | feature | rider pays the offered price; drop "your offer" | awaiting confirmation | - | Implemented (21d08a6): the request carries the listing's advertised price and the tip UI is gone; old tip messages parse for one cycle. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-25 | feature | friendly auto-whisper to the offering mage when requesting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the offering mage after the request, lockdown-guarded. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-26 | feature | friendly auto-whisper reply to the requester when accepting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the requester on accept, same lockdown mechanics as MUB-25. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-32 | feature | payment confirmation whisper to the rider | awaiting confirmation | MUB-32.md | Implemented per spec and tested offline. Outstanding: in-game confirmation of the money-delta payment whisper; VERIFICATION.md section 12. |
| MUB-33 | feature | stats tab: provider and rider statistics | awaiting confirmation | MUB-33.md | Implemented per spec: stats schema, counters and the Stats tab; playtest confirmed the tab renders. Outstanding: counters need real traffic (A hosts no portal spell); VERIFICATION.md section 12. |
| MUB-34 | feature | food and drink refreshments with portals | awaiting confirmation | MUB-34.md | Implemented per spec on both sides; the beta.4 playtest confirmed the offer-row rework. Outstanding: the broadcast leg needs a sending client; VERIFICATION.md section 12. |
| MUB-35 | feature | rider review of the driver (1-5 stars) | awaiting confirmation | MUB-35.md | Implemented per spec: the review packet, its handling and the Find-tab rate row. Outstanding: send and receipt need a ride to review (A has no portal spell); VERIFICATION.md section 12. |
| MUB-36 | feature | driver note visible to riders | awaiting confirmation | MUB-36.md | Implemented (b12ca8e): one global note per driver, the My Portals editor and the Find-tab note line; playtest confirmed the line renders. Outstanding: the B-to-A leg needs a sending client; VERIFICATION.md section 12. |
| MUB-39 | feature | copy rename: "Refreshments" to "Muber Eats", "Drink" to "Water", code identifiers for consistency | awaiting confirmation | MUB-39-rename-muber-eats-water.md | Implemented per spec; the beta.5 playtest confirmed the My Portals label and the Statistics lines. Outstanding: the water tooltip and Find-tab check need a learned portal; VERIFICATION.md section 13. |
| MUB-45 | feature | Favorites: mark favorite drivers, a Favorites tab, per-favorite notes | awaiting confirmation | - | Implemented: the favorite toggle on Find rows, the Favorites tab and per-favorite notes; the beta.1 playtest confirmed the tab, icon and empty state. Outstanding: the favoriting flow needs a driver listing visible to A; VERIFICATION.md section 14.2. |
| MUB-47 | feature | Star rating: dimmed by default, colored on hover up to the hovered star | awaiting confirmation | - | Implemented: the stars render dimmed by default and hovering colors stars 1..N. Outstanding: in-game confirmation of the hover paint. |
| MUB-48 | feature | Table column headers with dividers; yellow header font | awaiting confirmation | - | Implemented: yellow column headers with hairline dividers on both tabs; the beta.1 playtest confirmed headers and dividers on both tabs. Outstanding: the yellow-against-gold check needs a driver row visible to A; VERIFICATION.md section 14.6. |
| MUB-49 | design | Favorites tab overflow handling | awaiting confirmation | - | Answered: the favorites list is already a ScrollFrame; the resize grows the viewport and a regression test pins the scroll (f9ac5b6). Outstanding: in-game confirmation needs 20+ favorites saved; VERIFICATION.md section 15. |
| MUB-50 | feature | Plain "Remove" button per favorites row | awaiting confirmation | - | Implemented (f9ac5b6): a plain Remove button replaces the row icon. Superseded by MUB-55 (the Favorites redesign replaces it with a right-edge remove icon); confirmation deferred to MUB-55. Proof: VERIFICATION.md section 16. |
| MUB-54 | feature | Find/Network UI tweak batch (seven Part 1 tweaks) | open | - | Filed from the 2026-12-22 beta.5 playtest (Part 1 confirmed); seven cosmetic/UX tweaks for beta.6. Proof: VERIFICATION.md section 16. |
| MUB-55 | feature | Favorites tab redesign: table layout + right-edge remove icon | open | - | Filed from the beta.5 playtest; supersedes MUB-50's plain Remove button. Proof: VERIFICATION.md section 16. |
| MUB-56 | feature | Statistics tab redesign: two-column table + coin icons | open | - | Filed from the beta.5 playtest. Proof: VERIFICATION.md section 16. |
| MUB-57 | feature | Tab order: Favorites moves after My Portals | open | - | Filed from the beta.5 playtest; new order Find, My Portals, Favorites, Statistics, Network. Proof: VERIFICATION.md section 16. |
| MUB-58 | feature | Rating stars: original bundled golden star | open | - | Filed from the beta.5 playtest; original Muber-drawn art, not a copy of FDJ's (unlicensed). Proof: VERIFICATION.md section 16. |
