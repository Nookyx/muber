# MUB-10: remove the WHO Mage search

Status: implemented in 0.12.0-beta.1 (commit dacd17f), awaiting in-game
confirmation. Decided 2026-12-18 (user): remove WHO completely, including
code, tests, steering, docs and knowledge. Saved WHO candidates are left to
expire on their own (no migration). Independent of MUB-7 to MUB-9.

## Why

- The "Scan for Mages" button runs a Blizzard `/who` search for Mages
  (`Core/WhoDiscovery.lua`). WHO returns every online Mage, almost all
  without Muber, and Muber can only tell them apart by whispering each one.
- Muber Mages are already found without WHO: every client joins MuberNet
  and announces `H` on the channel, and offering Mages send `D` beacons on
  the channel about every 60 s. WHO only adds a Muber Mage whose channel join
  failed; there is no field data showing that happens.
- Cost: up to 50 candidates per click, each probed up to `CandidateTries` = 2
  times from the shared `QueryCap` budget. A candidate who logs out before
  the probe produces a "No player named ... is currently playing" line
  (hidden since the beta.14 MUB-1 fix, but still a wasted whisper). The
  beta.9 probe storm was driven by 49 WHO candidates. `SetWhoToUi(true)` also
  changes a global client setting for up to 20 s.
- AGENTS.md hard rule 9 says the WHO experiment must not drive production
  behavior, but `HandleResults` feeds `Discovery.Discover` and forces a probe
  round.

## Removal inventory

Line numbers are from commit `89da3ed`; re-read each file before editing.

### Runtime code

| File | Change |
| --- | --- |
| `Core/WhoDiscovery.lua` | Delete the file. |
| `Muber.toc:24` | Remove `Core/WhoDiscovery.lua`. |
| `Muber.lua:9` | Remove `"WHO_LIST_UPDATE"` from the registered events. |
| `Muber.lua:82-83` | Remove the `WHO_LIST_UPDATE` branch. |
| `Services/PortalServices.lua:110` | `Services.ScanForMages(useWho)` becomes `Services.ScanForMages()`. |
| `Services/PortalServices.lua:119-121` | Remove `whoOK` and the `WhoDiscovery.Start()` call; the return value becomes `channelOK or knownPeers > 0`. |
| `Services/PortalServices.lua:129` | Replace the message that mentions WHO, for example: "MuberNet is not joined and no known whisper contacts are due for a refresh. Muber keeps retrying the channel automatically." |
| `UI/MainFrame.lua:358` | The Scan button calls `ServicesMod.ScanForMages()` without an argument. |
| `UI/MainFrame.lua:473` | Remove the sentence "Scan for Mages also runs a Blizzard WHO search." from the footer. |
| `Core/Commands.lua:29` | Remove the help line about the Blizzard WHO query. |
| `Core/Database.lua:66-67` | Remove `NS.State.lastWhoScan` and `NS.State.whoScan`. |
| `Core/Database.lua:88` | Remove `who = 0` from `NS.State.networkCounts`. |
| `Core/Net/Discovery.lua:32` | Remove `WHO = 4` from `SOURCE_RANK` (renumber the rest). |
| `Core/Net/Discovery.lua:230` | Comment: drop "WHO," from the candidate-source list. |
| `Core/Net/Discovery.lua:436-443` | `ProbeFreshLimit`: the default branch now covers LEGACY and UNKNOWN only; update the comment and use the renamed constant (see Constants). |
| `Core/Net/Discovery.lua:461` | Remove `"WHO"` from the `full` source order. |
| `Core/Net/Discovery.lua:466` | Remove `WHO = 6` from the rank table (renumber). |
| `Core/Net/Discovery.lua:499` | Comment: describe the beta.9 storm as "stale candidates" without WHO. |
| `Core/Net/Discovery.lua:529` | Comment: drop "WHO/" from the list. |
| `Core/Net/Discovery.lua:920-924` | `StatusText`: remove the WHO count and the `%d WHO` part of the format string. |
| `Core/Net/Diagnostics.lua:121` | Remove `local who = discovery.Candidates("WHO")`. |
| `Core/Net/Diagnostics.lua:141-142` | Remove the "WHO suggestion (unverified)" `PrintEntries` call. |
| `Core/Constants.lua:50-53` | Rename `ProbeFreshWHO` to `ProbeFreshLegacy` (same value, 30 min) and drop WHO from its comment. |
| `Core/Constants.lua:162, 165` | Comments: drop the WHO mentions. |

### Saved data (decided: let them expire)

No migration and no schema bump. Saved candidates with source `WHO` stay in
`MuberDB.network.candidates` after the code is gone:

- They are never probed again, because `WHO` is no longer in the round's
  source order.
- They still count in `Discovery.Count()` and `ListPeers(true)` until
  `PruneTable` removes them at `CandidateTTL` (14 days after their last
  suggestion). No new WHO entries can appear.
- `/muber peers` no longer prints a WHO section, so the leftovers are not
  shown there.

### Tools and tests

| File | Change |
| --- | --- |
| `tools/check.lua:154` | Remove `C_FriendList = true` from `FORBIDDEN` (WHO was its only user). |
| `tests/harness.lua:451-452` | Remove the `whoResults` and `whoCount` client fields. |
| `tests/harness.lua:639-652` | Remove the WHO list surface and `env.C_FriendList`. |
| `tests/module_test.lua:9, 12` | The comment's TOC file count 18 becomes 17; the module count 16 becomes 15. |
| `tests/module_test.lua:17` | Remove `"Core.WhoDiscovery"` from the module list. |
| `tests/network_test.lua:581-617` | B1 test: rename to "MUB-3 B1: stale legacy and helper candidates are not probed", seed with `"LEGACY"` instead of `"WHO"`, and update the comments and the `ProbeFreshWHO` comment on line 601. LEGACY has the same freshness bound, so the assertions stay. |
| `tests/network_test.lua:647, 657, 666, 707, 741, 752` | Seed with `"LEGACY"` instead of `"WHO"`. |

New test (keep it short), in `tests/module_test.lua`:
`NS.Modules["Core.WhoDiscovery"]` and `NS.WhoDiscovery` are nil.

### Steering, docs and knowledge

| File | Change |
| --- | --- |
| `AGENTS.md:45` | Remove the `Core/WhoDiscovery.lua` row from the repository map. |
| `AGENTS.md:95-98` | Remove hard rule 9 and renumber rules 10-14 to 9-13. |
| `.agents/skills/muber-addon-workflow/SKILL.md:85` | "hard rule 14" becomes "hard rule 13". |
| `README.md:17` | Drop "WHO," from the candidate list. |
| `README.md:39` | Remove the paragraph about the Scan for Mages WHO query. |
| `README.md:45, 47, 48` | Drop the WHO mentions ("WHO throttling", "WHO suggestions", "WHO behaviour"). |
| `docs/specs/KNOWLEDGE.md` | Add one entry under a new "Removed features" heading: WHO Mage search removed in MUB-10, with the reasons from "Why" in one to three lines, so nobody re-adds it without the history. |

Not changed, because they are history: existing `CHANGELOG.md` entries and
the MUB-1 tracker notes.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`. Lua 5.1 is not
  installed on the maintainer machine; run both in a disposable Docker
  container and remove it afterwards.
- Residual gate: `git grep -n "WHO\|WhoDiscovery\|FriendList"` (tracked files;
  the gitignored `dist/` zips are local build artifacts) shows no live WHO code
  path and no user-facing doc. Allowed residuals, all history or removal
  records: `LICENSE` ("whoever"), `CHANGELOG.md` history, this spec, the
  `KNOWLEDGE.md` removal entry, the MUB-10 tracker row, the mandated regression
  test in `tests/module_test.lua` (it names `Core.WhoDiscovery` to pin the
  removal), and the MUB-6/7/8 planning notes plus the MUB-6 tracker row (written
  aware of MUB-10). The MUB-6 probe command
  (`C_FriendList.GetFriendInfoByIndex`) is the literal friend-list API the
  maintainer types in-game, unrelated to WHO, and stays as-is. The literal
  allow-list first drafted here (LICENSE, CHANGELOG history, MUB-1 tracker
  notes, the KNOWLEDGE removal entry, this spec) could not pass because this
  spec mandates the test above; the user approved this intent-based reading
  2026-12-18.
- `CHANGELOG.md`: the release that ships this gets the line "Scan no longer
  runs a Blizzard /who search; Muber finds Mages through MuberNet and known
  contacts only." (added at release time per the `muber-release` skill).
- `VERIFICATION.md`: no WHO step exists; nothing to change.

## Decisions

- Hard rule 9 in AGENTS.md is removed and rules 10-14 are renumbered to 9-13
  (user decision 2026-12-18). Update the one cross-reference in
  `.agents/skills/muber-addon-workflow/SKILL.md` (see the steering table).
