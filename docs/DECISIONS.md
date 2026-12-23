# Decision log

Decisions made without the user present, per the `implement-unattended`
skill (`.agents/skills/implement-unattended/SKILL.md`). A working
surface, not an archive: it only holds unresolved decisions from the
current open cycle, and its normal state is the "No entries yet." footer
below. When the user confirms or declines an entry, its durable facts move
to `docs/specs/KNOWLEDGE.md` or the relevant spec and the entry moves to
the archive (`docs/archive/DECISIONS-history.md`); an unattended iteration
starts a fresh cycle.

Entries are appended at the bottom, oldest first, one per decision. Each
entry carries:

- **Decision:** what was chosen.
- **Alternatives:** the options considered, each with its 1-10 rating.
- **Why:** the grounding that decided it.
- **Revisit:** how the user can change or undo it later.

## 2026-12-23 - MUB-59 verdict: containment and attribution, not a root-cause fix
- Decision: the star-click audit found no reachable Lua error in the beta.6 shipped path (every step provably guarded, the TGA byte-verified, seeds well-formed), so beta.7 hardens `UI:Refresh()` instead: the badge and the active-tab refresh each run under their own pcall, and a failure prints one tab-attributed diagnostic ("Muber's <Tab> tab refresh failed: <err>") instead of surfacing from the clicked control. A regression test pins both halves. The exact error text stays a pending user item: if the error recurs, the diagnostic plus `/muber debug` identifies it in one report.
- Alternatives: keep hunting a root cause that is not reachable offline (3/10: the path is provably guarded; more reading adds nothing); revert the stars to Muber-drawn art (2/10: the asset is byte-verified innocent and the revert loses the art the user asked for); ship the containment silently without the diagnostic (4/10: attribution is the whole value if the error was real).
- Why: the star click is one of the few synchronous `UI:Refresh()` callers, so a tab-refresh failure surfaces from it - the only mechanism the audit could ground; the full audit lives in `docs/specs/MUB-59-star-click-lua-error.md`.
- Revisit: if the user reports the diagnostic text, the named tab is the failing refresh; fix that shape directly.

## 2026-12-23 - MUB-55: the driver rating rides the D beacon as field 12
- Decision: a per-mage rating does not exist locally, so the driver's average rating (one decimal, absent with no reviews) rides the D beacon as additive field 12; old clients ignore the trailing field, new clients read nil from old beacons and hide the rating in the Favorites row. The tail slots stay contiguous with "" placeholders, matching the Muber Eats/note tail discipline.
- Alternatives: a separate rating packet type (4/10: more traffic, pacing and code for one number); hide the rating entirely (5/10: the user asked for ratings in the Favorites rows; absence is a valid fallback but loses the data); a local-only "your rating of this driver" (2/10: that is not what was asked).
- Why: the beacon tail is already additive (fields 9-11) and the worst-case pack stays inside the 250B cap (~220B); rule 13 keeps the wire compatible for one cycle, and trailing-field addition is the established pattern.
- Revisit: if the wire budget ever tightens, field 12 is the first to drop - it is the newest and carries no booking data.

## 2026-12-23 - MUB-55: FavoriteState reads the live tables; presence alone counts online
- Decision: the new `Services.FavoriteState(name)` returns {online, offering, zone, rating}: online = fresh listing OR fresh presence (the 15-minute window via a new `NS.PresenceTTL` constant matching the Presence sweep), offering = fresh listing only, zone = the listing zone else the presence zone, rating = the listing rating only. The Favorites rows render from this single read and hide what it cannot ground.
- Alternatives: inline the same logic in FavoritesTab (4/10: duplicates the TTL rules outside Services); require a listing for online (6/10: the user asked for presence info - online without an offer should still read online); a presence-table rewrite carrying the rating (3/10: rating belongs to the offer, and presence rides a different packet).
- Why: the Find tab's freshness rules (ListingTTL/WhisperListingTTL) are the addon's existing definition of "offering right now"; FavoriteState reuses them so both lists agree.
- Revisit: if presence-only-online reads stale in game, tighten `NS.PresenceTTL`; it is one constant and only new code reads it.

## 2026-12-23 - MUB-55 v2: the two-row favorites geometry, agent's call on the extra fields
- Decision: 46px row pitch (42px rows); the name column becomes a two-row driver block - line 1 the 12px presence circle, the mage-blue name (width 116) and the green/red online-offline label; line 2 the dimmed zone (online only), the 12px star plus the one-decimal rating and the green "Offering" indicator; the note column moves to x=252 (width 940), tightening the name-to-note gap as asked; the remove icon re-centers at -8,-11.
- Alternatives: three-line rows (4/10: too tall - the viewport shows ~13 rows); single rows with the state in a tooltip (3/10: the user rejected the beta.6 single-row table as "still boring"); a wider name column with the status wrapped inside (5/10: the separate label column keeps the Online/Offline read scannable).
- Why: the user's directive ("name first row, location second row") plus "make up your own conclusion of a good layout for the other fields"; the Find tab's 1228px list width stays so the two lists read alike.
- Revisit: every geometry constant is local at the top of `UI/FavoritesTab.lua`; the row test pins the numbers.

## 2026-12-23 - MUB-56 v2: one icon per stat row, proven-render art only
- Decision: every stat row carries an icon in the column margin, drawn only from art already proven to render on this client (the KNOWLEDGE.md rule): the faction portal atlas on Accepted portals, CoinIcon on both gold rows, StarIcon on Reviews, MuberEatsIcons.Food on both Muber Eats rows, NoteIcon on Requests sent, the friends-status-online atlas on the rider Accepted row, `portal.icon` on the city rows. The "Per city:" subheader carries no icon.
- Alternatives: hunt a dedicated checkmark/envelope for Accepted (5/10: KNOWLEDGE says index presence does not imply render, and no clean match turned up); no icons, text only (3/10: the user asked for an icon on every stat); one icon per column (4/10: the ask was per row, not per column).
- Why: the statusDot atlas is already proven in production FindTab, and the coin/star/food/portal icons are proven in My Portals and Find rows; new art is the only render risk and the ask does not need it.
- Revisit: the icon map is the per-row table inside RefreshStats; swap any entry by editing one line.

## 2026-12-23 - MUB-56 v2: the city table is faction-specific and always complete
- Decision: both columns list all three cities of the player's own faction, always - a zero row is a stat too - filtered at render time by `Util.Faction()` vs `portal.faction`, so a stray opposite-faction per-city record never renders. The 12-per-column pool still fits (8 rows plus spare).
- Alternatives: show only cities with data, the beta.6 behavior (5/10: the ask implies a stable faction-specific table, and zero rows are honest stats); show all six cities with the other faction's dimmed (3/10: contradicts "a Horde client must not show Alliance city stats").
- Why: the user's ask is faction-specificity; a fixed table also keeps the icon rows reading consistently down each column.
- Revisit: the filter is one `if portal.faction == faction` in each half of RefreshStats.

## 2026-12-23 - MUB-60: mage blue on every name render, the broadest reading
- Decision: `NS.MageNameColor` (#3FC7EB, the mage class color) prefixes every site where a list identifies a mage: the Find row names, the "Request a portal from ..." selection label, the "Latest request:" line, the My Portals request-row customer name and the Favorites row names. Inline `|cff...|r` codes match the existing status-color style.
- Alternatives: list rows only, leaving the two info lines plain (6/10: a narrower reading of "every list ... ,"; both info lines also identify a mage); class colors for all classes (2/10: the addon is mage-only and the user named mage blue).
- Why: the user's phrasing ("Mage names in EVERY list") plus the class color's purpose - marking a person wherever a list identifies one; the constant landed with the MUB-55 v2 commit because the Favorites row was already blue there.
- Revisit: dropping the prefix at any site is deleting one concatenation; a test pins each site.
