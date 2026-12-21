# MUB-14: Choose a different addon-list icon

Status: fixed 2026-12-21, awaiting confirmation (unattended pick: the
`dungeon` minimap atlas; see docs/DECISIONS.md). Filed 2026-12-20 from user
feedback: the addon-list icon should be reconsidered; the user likes "the
swirl icon that is used on map addons to show where dungeons are"; proposals
must be neutral (not faction-specific, not city-bound) and the user must be
able to see the icons before any implementation.

## Requirement

Replace the addon-list icon (the `## IconAtlas:` line in `Muber.toc`, today
`portalblue`) with an icon the user chooses, from a set of neutral
(non-faction, non-city-bound) portal-like candidates, after the user has
actually previewed them in game. Proposals only until the pick; no
implementation in this ticket.

## Current behavior (grounded)

- `Muber.toc:4`: `## IconAtlas: portalblue` is the addon-list icon. There is
  no `## IconTexture:` line.
- A TOC icon change needs a full client restart to show in the addon list: the
  icon is read at addon load, so `/reload` is not enough.
- Inline chat texture probes (`|T`/`|A` prints) are unreliable on Forever: the
  2026-12-19 probe echoed the command text instead of rendering (VERIFICATION.md
  section 10, KNOWLEDGE.md). The large-frame probe is the reliable "see it"
  method.
- `inv_12_mage_portal` (FileDataID 7294992) is in the index but does NOT
  render on Forever (MUB-11, settled 2026-12-19). Excluded from every
  proposal.
- No WoW client is installed on the development machine, so candidates cannot
  be exported to PNG here; every preview happens on the user's client.

## Candidates (grounded against the Forever file index, build 1.60.1.71427)

Neutral portal-like (no faction, no city). File icons are checked with
`SetTexture`, atlas entries with `SetAtlas`:

| Candidate | Kind | FileDataID / atlas |
| --- | --- | --- |
| `inv_netherportal` | file | 2065615 |
| `spell_warlock_demonicportal_green` | file | 607512 |
| `spell_warlock_demonicportal_purple` | file | 607513 |
| `inv_misc_ticket_tarot_portal_01` | file | 134492 |
| `inv_12_mage_teleport` | file | 7294993 |
| `portalblue` / `portalred` / `portalpurple` | minimap atlases | objecticonsatlas.blp |

Swirl-like (for the "map-addon dungeon swirl" the user likes):

| Candidate | Kind | FileDataID / atlas |
| --- | --- | --- |
| `inv_magic_swirl_color1`..`color5` | file | 5929584, 5929585, 5929586, 5929588, 5929589 (there is no 5929587) |
| `ability_ironmaidens_swirlingvortex` | file | 1035054 |
| `spell_nature_cyclone` | file | 136018 |
| `dungeon` / `dungeonskull` | minimap atlases | objecticonsatlas.blp |

Faction-specific atlases (`mageportalhorde`, `mageportalalliance`,
`warlockportalhorde`, `warlockportalalliance`) are deliberately excluded: the
user asked for neutral. City-bound art is excluded for the same reason.

## Open question: which "swirl"?

The "swirl icon map addons use to show dungeons" is not a single standard
Blizzard asset that can be pinned from the file index: many map addons draw
custom swirl markers, and the closest Blizzard minimap dungeon markers are the
`dungeon`/`dungeonskull` atlas entries, which are marker-style rather than
swirl-style. This stays an open question for the user: either name the addon
the swirl was seen in, or pick from the preview below.

## Preview method (the user must see the icons before picking)

Large-frame probe, out of combat (the VERIFICATION.md section 10 procedure).
Run one command at a time and look at the screen centre; each command reuses
the same `MuberIconProbe` frame and just swaps its texture. The frame is not
saved: `/reload` removes it, `/run MuberIconProbe:Hide()` hides it early.

### File-icon candidates (`SetTexture`, 12 commands)

Neutral portal-like:

```
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_netherportal") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\spell_warlock_demonicportal_green") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\spell_warlock_demonicportal_purple") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_misc_ticket_tarot_portal_01") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_12_mage_teleport") f:Show()
```

Swirl-like:

```
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_magic_swirl_color1") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_magic_swirl_color2") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_magic_swirl_color3") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_magic_swirl_color4") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\inv_magic_swirl_color5") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\ability_ironmaidens_swirlingvortex") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\spell_nature_cyclone") f:Show()
```

### Atlas candidates (`SetAtlas`, 5 commands)

Same frame; replace the `SetTexture(...)` call with `SetAtlas(...)` (the
element scales to fill the frame):

```
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetAtlas("portalblue") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetAtlas("portalred") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetAtlas("portalpurple") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetAtlas("dungeon") f:Show()
/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(96,96) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetAtlas("dungeonskull") f:Show()
```

### Inline chat variants (optional, known-flaky on Forever)

The 2026-12-19 session showed inline `|T`/`|A` prints echoing as literal text
instead of rendering (chat-frame quirk), so these are cosmetic only; the
large-frame probe above is the reliable method:

```
/run print("|TInterface\\Icons\\inv_magic_swirl_color1:32|t |TInterface\\Icons\\inv_netherportal:32|t")
/run print("|A:portalblue:32:32|a |A:dungeon:32:32|a")
```

### Render caveat (MUB-11)

`inv_12_mage_portal` (FileDataID 7294992) is in the Forever index but renders
nothing on the client (MUB-11, settled 2026-12-19). `inv_12_mage_teleport`
(7294993) is in the same `inv_12_mage_*` family, so see it with the probe
rather than assuming index presence implies a render.

### Checking the addon-list art itself

Edit the `## IconAtlas:` line (or add `## IconTexture:` for a file icon) in
`Muber.toc` and restart the client fully (`/reload` is not enough: the icon is
read at addon load).

## Design

Proposals only. Once the user picks: change the single `## IconAtlas:` (or add
`## IconTexture:` for a file icon) line in `Muber.toc`, restart the client,
and confirm the addon list shows the new icon. No Lua, wire, state or
protocol change. If the pick is a file icon that has never been render-verified
on Forever, verify it with the large-frame probe first (MUB-11's lesson: index
presence does not imply in-game render).

## Test plan

- No unit test can prove addon-list art. The gate is the in-game addon list
  after a full restart.
- `tools/check.lua` validates the TOC; an `## IconAtlas:`/`## IconTexture:`
  line change must keep the TOC valid.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` (unchanged code, but the
  TOC is edited).
- In game: full client restart, addon list shows the chosen icon.
- `CHANGELOG.md` entry when it ships.