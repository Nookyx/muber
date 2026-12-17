# 19 - Unlearned portal button label overflows the button

Status: decided.

## Playtest report (beta.7 batch)

The unlearned-portal button label overflows the 192px button: the
`[NOT LEARNED]` prefix plus the city name is too long for the button width
(the button is 192px wide with an icon inset, `UI/MainFrame.lua:376`).

## Mechanism grounded in the code

- `UI:Refresh` (`UI/MainFrame.lua:227-244`) builds the unlearned label as
  `|cff888888[NOT LEARNED]|r ` .. `portal.name` (e.g. "[NOT LEARNED]
  Thunder Bluff", 27 characters) and then calls `button:Disable()` (:243).
- The learned label is shorter: `[ON] Stormwind  5g`-shaped.
- The button is 192px (`:376`) with `GameFontHighlightSmall` and an icon
  added by `AddButtonIcon`; the long prefix pushes the text past the edge.

## Engine constraint (why not "disabled + tooltip")

`SetMotionScriptsWhileAllowed` does not exist on Forever, so a disabled
button cannot fire `OnEnter`/`OnLeave` at all. The common pattern of
greying out a button and explaining on hover is unavailable: a disabled
button shows no tooltip. The button must stay enabled for the tooltip to
work.

## Design (decided)

In `UI:Refresh`'s portal loop:

1. **Label**: for `learned == false`, use a fully greyed
   `Name (unlearned)` label:
   `|cff888888` .. `portal.name` .. ` (unlearned)|r`. This is shorter than
   the current prefix form and reads as one greyed phrase.
2. **Enabled state**: never `Disable()` the portal button in Refresh; the
   button stays enabled in both learned and unlearned states (remove the
   `button:Disable()` branch at :243).
3. **Dynamic tooltip**: on each Refresh, replace the button's tooltip with
   one that matches the current learned state:
   - learned: the existing "Toggle whether <name> is included in your
     portal advert." text (drop the now-wrong "You must know the Portal
     spell." clause, which only made sense for the disabled state);
   - unlearned: "You haven't learned Portal: <name> yet, so it cannot be
     offered."
   `SetControlTooltip` already exists (`UI/MainFrame.lua:24-34`); calling
   it per Refresh overwrites the OnEnter/OnLeave scripts, which is fine.
4. **Click behavior**: unchanged. Clicking an unlearned button calls
   `ServicesMod.SetDestination(portal.code, not MuberDB.destinations[portal.code])`
   (`:377`); the destination is nil for an unlearned portal, so the call is
   `SetDestination(code, true)` and hits the existing guard
   (`Services/PortalServices.lua:308-310`), which prints "You haven't
   learned Portal: X. It won't be advertised." and returns false. No
   callback change is needed; the guard is the guidance.

Edge cases kept working:

- A portal enabled in the DB whose spell is later forgotten: Refresh shows
  the greyed unlearned label; a click calls `SetDestination(code, false)`
  (the guard only fires for `enabled == true`), which simply disables it.
- Learning the spell mid-session: the next Refresh shows the learned label
  and price; the tooltip updates with it.

## Test plan

Rewrite the existing test "portal buttons carry city icons and disable
unlearned portals" (`tests/ui_test.lua:56-89`), which asserts the old
`[NOT LEARNED]` text and disabled state:

1. Unlearned button text contains `Ironforge (unlearned)` and does not
   contain `[NOT LEARNED]` (the test client knows only Stormwind).
2. The unlearned button is still enabled (`IsEnabled()`).
3. Clicking the unlearned button prints the SetDestination guidance
   ("You haven't learned Portal: Ironforge").
4. Tooltip is dynamic: run `OnEnter` on the unlearned button and assert
   `GameTooltip.text` says the portal is not learned; learn the spell
   mid-session with the test-only harness helper
   `env.LearnSpellForTests(spellID)` (the harness builds the IsSpellKnown
   set once at client creation, so mutating `knownSpells` alone does not
   work), call `UI:Refresh()`, run `OnEnter` again, and assert the text
   switched to the toggle wording without the old "You must know the
   Portal spell" clause.

The test fails before the fix (old label form, disabled button, static
tooltip) and passes after.

The layout tests at `tests/ui_test.lua:101-133` (item 18, learned portals)
are unaffected: they use `ALLIANCE_MAGE_SPELLS`, so all their portals are
learned.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.