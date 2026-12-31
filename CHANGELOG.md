# Changelog

## 0.24.0-beta.2

- Mages now see whether they are offering portals in the top band of the window, beside the connection status, so you no longer need to open Offer Rides to check.
- The Rune of Portals count sits beside that status in the top band, and the Start offering and Stop offering buttons now sit at the bottom of the Offer Rides form, below your portal, price, food and water settings.
- The number of drivers currently offering shows in the network diagnostics in Settings and in `/muberx debug`, alongside the other network counts.

## 0.24.0-beta.1

- Muber is now MuberX: the addon has been renamed because another addon already uses the Muber name, and you need to install fresh, since the old and new builds no longer see each other on the network.
- Delete the old Muber folder before installing MuberX, and use the new `/muberx` command (short form `/mx`); your prices, favorites, notes and settings start fresh under the new name.
- Everything else works as before: request portals from drivers, offer portals at your own price, add food and water with Muber Eats, and rate rides.
- Settings now leads with the Behavior switches, followed by the Network connection controls, Appearance, and Diagnostics last with the status lines inside it.
- The Scan button and its messages now use plain language, the empty driver list explains that MuberX checks on its own, and Settings > Diagnostics gains a Peers button beside Help, Network Test and Debug.

## 0.23.0-beta.7

- Internal cleanup only: no player-visible changes in this release.

## 0.23.0-beta.6

- Driver and rider ratings are now independent: one side rating the other no longer blocks the other side from rating back on the same ride.
- Offer Rides no longer shows a rider's average as a whole number after you rate them; the average shown stays the one from their request.
- Offer Rides rows now show the rider's rating as a small star beside the score on Pending, Accepted and Completed rows alike. After you rate a rider, the row blends both facts, like "4.5/5 - Rated 5/5", and hovering the star explains what each part means. Rating a rider now uses five small stars at the far right of the row instead of a menu, and the Request a Ride rate row uses the same smaller stars.

## 0.23.0-beta.5

- Right-clicking a name on Request a Ride, Offer Rides, or Favorites now offers Whisper and Invite, and Invite sends the party invite to that character by their full name. On Request a Ride the right-click now works on the mage name only, like the other tabs, instead of the whole row.

## 0.23.0-beta.4

- On Classic the "Muber - Mage Uber" title and the connection bubble are visible again in the top band: they now draw above the portrait-metal border, which was covering them.
- Whisper messages now say what was agreed, including food and water: requests and acceptances name the destination, any eats booked (free or paid), and the total to pay; declines and cancels whisper the reason instead of going silent; payment confirmations thank the rider and wish them safe travels. Payments now also confirm against the full agreed total, so a payment covering the portal plus eats counts instead of slipping through.
- Statistics now lines up the driver and rider columns row by row, with the same icon for the same kind of stat, and drivers now see requests received and their request acceptance rate alongside riders.
- Statistics averages and acceptance rates stay on screen when there is nothing to average yet, showing "No rides yet" or "No requests yet" instead of disappearing.
- Accepting a request now checks before inviting: a rider already in your party or raid (scanned across all 40 raid slots) needs no invite, and a full party fails fast with a chat line and a whisper to the rider instead of a generic failure. An invite deferred by combat now reports its real outcome when combat ends instead of failing silently, and failed invites whisper the rider.
- Accepted rows show an Invite button after a failed or deferred invite (or when auto-invite is off), so a rider can be invited again without typing `/invite`.
- Accepting a request now says the invite was sent rather than claiming it landed, and an invite to a rider who is not playing is caught from the client's "Cannot find player" line within ten seconds: the row marks the invite failed, the rider gets a failure whisper, and the Invite button appears. When the line arrives as a secret value it cannot be read, so the invite stays unverified as before. The second client wording ("No player named ...") marks the record too, and invite failures no longer count toward the not-found suspect pause that can mute automatic scans.
- Settings gained an auto-invite switch in Behavior (Mages only, on by default), and the whole Settings tab is now scrollable on both appearances, so future settings need no space reclaiming.

## 0.23.0-beta.3

- `/muber debug` now starts with the installed Muber and protocol versions and also reports presence and valid incoming packets, so a bug report can be matched to a build and a discovery state; duplicate channel lines are gone.
- The playtest seed now uses generated, Title Case First Last names within the Forever 12 + space + 12 cap (including a 25-char maximum) instead of ALL-CAPS placeholders and numbered role labels, so seeded names sound real while being very unlikely to collide with a real player. Seed builds only; no wire or saved-variable change.

## 0.23.0-beta.2

- Cancel disappears in the same instant a request settles when the driver is not currently playing, instead of lingering for a split second.
- A request to a driver who is not currently playing now settles at once when the not-found reply arrives, with a chat line saying the request did not reach them, instead of hanging as Pending for five minutes. Cancel stays available while a request is Pending even if the driver's listing drops out, Request again only appears for a declined request, and a second request to the same driver and destination is refused while one is still pending. When a driver's listing drops out, riders now hear why: out of Runes of Portals (your pending request can still be accepted) or stopped offering, instead of the listing silently vanishing. A request that arrives while a driver is out of Runes of Portals is now held for 90 seconds instead of declined at once, so a driver who restocks at a vendor in time can still accept it; if still out of runes when the window closes, it declines with a chat line saying they may be back shortly.

## 0.23.0-beta.1

- The section headings on Request a Ride ("In your zone" and "Elsewhere") and on Offer Rides ("Accepted" and "Pending") are now collapsible, just like the categories in the game's profession window: click a heading to hide its rows behind a plus, and click again to bring them back. On the Modern appearance the headings use the flat theme instead of the game's list-header art.
- The sound pickers in Settings now list every sound alphabetically.
- The search boxes hide their clear "x" again when you click away after entering nothing, like the game's own search boxes.
- Tooltips are tidied: redundant hover text that only repeats a button or label is gone, and the remaining ones are shorter.
- Drivers can now rate riders: a Rate button sits on accepted rides, and finished rides gather under their own collapsible "Completed" heading with Rate and Remove buttons, so a ride no longer vanishes before it can be rated.
- Request rows show the rider's average rating when they have reviews, and the Statistics tab now opens with the rider's own rating average.
- Riders can Skip a ride they do not want to rate, or Skip all, so one unrated ride no longer blocks the rest of the rating queue. The rate row now shows a rating only for your latest ride, instead of keeping an older rating on screen while you request from someone else.
- Request lists keep more history before old entries fall away, and a chat notice appears when a list nears its limit.

## 0.22.0-beta.1

- The Classic window now has a new look, built from the same pieces as the game's profession window: a selectable Frame background in Settings (Classic only: Rock, Flat or Marble, defaulting to Rock), a metal portrait border in the top-left corner, and a portrait showing the portal art. Rock and Marble repeat their textures instead of stretching, and the Flat background keeps its soft, slightly transparent fill.
- The Modern window carries the same portal portrait in the top-left corner, ringed with a flat border instead of the textured metal.

## 0.21.0-beta.1

- The driver lists, favorites, and Offer Rides requests now scroll with the thin scroll bar used across the game UI, which appears only when the list overflows and stays where you left it when the list changes.
- On Offer Rides, Start offering now sits on the same row as the offering status, right after the status text, and the requests list below it shows one more row. The row lines up with the first row of the other tabs, and the offer form fits inside the window on every appearance.
- Ratings now use the Auction House star: a filled gold star beside a score, and a grey outline star where there is no rating yet, including when rating a driver after a ride and in Statistics. The stars in the rating prompt are a little smaller and sit centred on the label, and a favorite's score sits centred on its star.
- The remove icon on Favorites rows now uses the same close mark as the rest of the game, tinted red.
- Offer Rides rows now pitch evenly, and the Driver note row sits inside the offer form's background box on every appearance.
- Request a Ride and Favorites no longer carry a "Search" label; the search box sits right after the previous control.
- In Statistics, average price earned uses a different coin icon from gold earned and gold spent.
- In Settings, the Diagnostics section sits closer to the section above it, and the background box on Modern ends well above the window's bottom edge.
- The Request a Ride and Favorites search boxes now look like the game's own search fields, with a magnifying glass, a placeholder inside the box, and a round x that clears the search as you type.

## 0.20.1-beta.17

- Request a Ride now has a Sort dropdown beside Favorites first, on their own row under the filters. Choose Cheapest (the default), Highest rated, or Name; the order applies inside your zone and elsewhere separately, Favorites first still wins within each group, and your choice is remembered. The filter, sort and Scan rows sit closer to the tabs than before, and the driver list shows more rows than before.
- Offer Rides requests now show Accepted and Pending as separate headed groups, accepted first, so the two kinds are no longer told apart only by their buttons. The Requests heading row is gone; the Offer Rides tab counter now shows the total, accepted included, since accepted rides still need casting and payment.
- Every tab now starts its first row at the same height, so switching tabs no longer shifts the content by a couple of pixels.
- Statistics icons now match their other uses: the rider Accepted count carries the green checkmark from the minimap, and the Requests sent count carries a sealed letter instead of a note.

## 0.20.1-beta.15

- Declining a request now asks why: pick Busy, Wrong zone, No runes, Changed mind, or Other, and the rider sees that reason instead of a bare decline.
- The minimap checkmark for an accepted ride now sits slightly left of center, where it reads as centered.

## 0.20.1-beta.14

- The tabs are now Request a Ride and Offer Rides, with Driver headers and a Request Ride button, so the window reads in driver and rider terms. The minimap tooltip's first line now matches the window title, "Muber - Mage Uber".
- Drivers can mark an accepted ride complete. Both sides see the ride as done, and the rider can rate it straight away.
- Accepted rides now show Paid or Unpaid until the payment lands, on both the driver's and the rider's side. Free rides show neither.
- Clients on different versions will not see each other until both are updated.
- When a driver accepts or declines your request, you hear a distinct chime for each outcome (the decline chime uses the quest-abandoned sound by default), and the minimap button shows a small clock while your request waits and a checkmark once a ride is accepted. The Settings tab lets you pick both sounds and turn the alerts off.
- You can whisper a rider straight from a request by clicking their name, or from the request's Whisper menu with a right-click. Favorite names whisper on a left-click, and a right-click opens the same Whisper menu.

## 0.20.1-beta.13

- No player-visible changes: wording and internal naming were aligned with the driver and rider terminology from the previous build.

## 0.20.1-beta.12

- The tabs are now Request a Ride and Offer Rides, with Driver headers and a Request Ride button, so the window reads in driver and rider terms. The minimap tooltip's first line now matches the window title, "Muber - Mage Uber".

## 0.20.1-beta.11

- Offering portals now warns you once when your Runes of Portals drop to 3 or fewer, and pauses advertising automatically when you run out, so riders are not sent to a driver who cannot cast. It resumes on its own when you buy more runes, and a Settings switch turns the guard off.
- A portal request now shows as Queued until the client actually accepts the send, instead of claiming "sent" the moment it enters the outbox; a failed send drops the request instead of leaving a false Pending row. No wire change.

## 0.20.1-beta.10

- You can now cancel a portal request while it is still waiting for an answer, and a driver can cancel an accepted ride. Both sides see the ride as cancelled.
- Unanswered requests now expire after a few minutes instead of lingering until the next login.
- Clients on different versions will not see each other until both are updated.
- The Settings Diagnostics section now has a Debug button that prints the same diagnostic report as `/muber debug`.


## 0.20.1-beta.9

- On the Statistics tab, characters that cannot offer portals now see only your rider history, stretched across the whole tab, instead of a driver section that would always stay at zero.
- Accepted rides stay on Offer Rides, grouped by destination, so you can see who you have promised a portal to and cast for the right city.
- Each accepted ride shows the price to be paid and any Muber Eats booked for it, so you know what to bring and what it earns.
- Muber Eats prices are quoted when a rider requests, so a pending request keeps the total the rider was promised even if you retune eats prices before accepting.
- The Offer Rides request list now scrolls, so every pending and accepted ride is reachable instead of hiding behind a "+N more" line.
- Seeded pending requests now quote eats prices the same way live requests do, so playtest rows also hold their totals when prices change.

## 0.20.1-beta.8

- You will see a new portal swirl in the addon list, in the window title bar, on the minimap button, and on the Offer Rides tab.
- The title-bar icon in the Classic appearance and the minimap button are a little smaller, so they sit comfortably in their header and ring.

## 0.20.1-beta.7

- The hidden rune motif behind the window is removed; the window renders as before. No wire or saved-variable change.
- Internal: no other behavior change. The channel code paths now call `NS.Net.Channel` directly, the harness enforces combat lockdown, and the static checks and release workflow were hardened. No wire or saved-variable change.

## 0.20.1-beta.6

- `/muber price` now accepts decimal prices (for example `0.50`), matching the price boxes. No wire or saved-variable change.
- Internal: no other behavior change. The dead code from the audit pass was removed, and the portal setters, Settings dropdowns, and Net tuning constants were consolidated behind shared helpers. No wire or saved-variable change.

## 0.20.1-beta.5

- Removed the accept chime: accepting a request is silent now. The incoming-request chime (Settings request-sound kit) is unchanged.
- Internal: no other behavior change. The Request a Ride tab's driver rows and request panel were split into their own modules behind the same UI methods. No wire or saved-variable change.

## 0.20.1-beta.4

- Internal: no behavior change. The booking flow and request-sound playback were split out of the portal services module behind the same entry points, and the test suite was deduplicated and split by area. No wire or saved-variable change.

## 0.20.1-beta.3

- Internal: docs only. A full refactoring audit (dead code, duplication, test and lint growth, phased fix plan) is recorded in `docs/REFACTORING-AUDIT.md`. No behavior change, no wire or saved-variable change.

## 0.20.1-beta.2

- Versioning restored from a clean slate: the wire protocol version and the saved-variables schema both start at 1. There are no migrations and no legacy name mappings; saved data and addon messages from earlier versions are not read. Install this version fresh.

## 0.20.1-beta.1

- Breaking clean slate: the saved-variables schema and migrations and the wire protocol version are gone. Saved data and addon messages from earlier versions are not read; install this version fresh. No other behavior change.

## 0.20.0-beta.1

- No behavior change: new version line. The ESC window close shipped in the previous beta. No wire or saved-variable change.

## 0.19.0-beta.28

- Pressing ESC now closes the main window instead of opening the game menu. No wire or saved-variable change.

## 0.19.0-beta.27

- Internal cleanup: no behavior change. Ticket ids, calendar dates and partial release strings were removed from code, tests, tools, docs and skills, beta-named test files were renamed to what they test, and `tools/check.lua` gained a scan that keeps them out. No wire or saved-variable change.

## 0.19.0-beta.26

- No code changes. A playtest confirmation closed the previous round and the implemented analysis and draft material was removed from the repository. No wire or saved-variable change.

## 0.19.0-beta.25

- fix round: the Request a Ride rate label now measures its text with `GetStringWidth`, so the stars hug the text for both short and 25-character names instead of over-reserving with a flat per-character pitch. The Statistics Ride History block shows the latest 10 entries under a heading that says so, in a taller Modern card that no longer clips the last row.
- Combat window behavior: the window now closes in combat (hiding a plain frame is not a protected call), while opening in combat defers to combat end with a chat line. No wire or saved-variable change.

## 0.19.0-beta.24

- fix round: the 25-character rate label no longer clips. Its character pitch rises from 7.5px to 10px (the 12px FRIZQT capital advance), and the seed's short rating driver is now a valid first+last name ("Al Bo"). Seed builds only: the ride history now plants twenty outgoing rides (reviewed or declined history behind the three rateable ones) so Statistics renders a full block, and the seeded "Freyja Frost" listing is renamed ("Tove Lind"). No wire or saved-variable change.
- feature: changing a Request a Ride filter (search, city, price, rating or here-only) now clears the current selection when the selected driver leaves the filtered list, keeping it when the driver still fits.

## 0.19.0-beta.23

- fix round: the Request a Ride rate row no longer crashes on refresh. The stars and "Rated" label were positioned from a `.width` field that only exists in the test harness; they now use the width just computed for the label text, and `tools/check.lua` gained a check banning direct `.width`/`.height` field reads in runtime code. UI-only; no wire or saved-variable change.

## 0.19.0-beta.22

- docs round: no behavior change. The tracker and verification checklist were audited to the current state (status moved from open to awaiting confirmation; stale proof sections pruned), and the Forever name-cap fact was generalized in KNOWLEDGE.md so every name sizing, keying or display follows the 25-char first-plus-surname maximum.

## 0.19.0-beta.21

- fix round: the seed's maximum-length rating driver is now a true Forever maximum, 25 chars (12-letter first name + space + 12-letter surname, "AAAAAAAAAAAA BBBBBBBBBBBB"), not 12. The rate-label character pitch is raised to 7.5px so the longest label keeps clearance from the stars. Seed-build only; no wire or saved-variable change.

## 0.19.0-beta.20

- fix round: the Request a Ride rate label no longer wraps. Its width is computed from the actual text length (7px per character) with wrapping disabled, and the five stars reposition from that width, so the row stays one clean line "Rate <driver>: <stars>" hugging short names and shifting right only as far as long names need. The seed's first two Accepted rides now use a short name ("Al") and a maximum-length 12-character name ("Qwertyuiop12") to verify both ends in game. UI-only; no wire or saved-variable change.

## 0.19.0-beta.19

- fix round: the "Driver note" label on Offer Rides is white instead of the gold-by-default font object. The playtest seed now plants three Accepted unrated rides (Seed Mages 2, 3 and 4) ahead of the Pending one, so rating them in game exercises the offline-drop advance: each artificial driver is unreachable, so each rating prints the offline line and the queue moves to the next. Seed-build only; no wire or saved-variable change.

## 0.19.0-beta.18

- fix round: when a rating send fails because the driver is offline (SendAddonMessage result 12), Muber now prints a chat line naming the driver and permanently drops that pending rating, so the queue advances to the next unrated Accepted ride instead of head-of-line blocking. Transient failures (throttle, lockdown) still leave the rating pending for a retry. Saved-variable field `reviewSkipped` added to outgoing records; no wire change.

## 0.19.0-beta.17

- fix round: the Request a Ride rate row now names the driver the stars will rate ("Rate <driver>:"), advancing newest-first through several Accepted unrated rides, and the "Rated N/5" state reads the newest reviewed ride instead of hiding behind a newer Pending request. UI-only; no wire or saved-variable change.

## 0.19.0-beta.16

- fix round: the playtest seed now puts the Accepted ride first (the latest outgoing request), so the "Latest request" line and the rating stars point at the same driver instead of the stars rating an older accepted ride while the latest line showed a pending one. The rating gate itself was already correct: stars and `SendReview` only ever open for an Accepted, unreviewed ride. Seed-build only; no wire or saved-variable change.

## 0.19.0-beta.15

- fix round: the two "Default price" labels on Offer Rides use the standard white font object instead of the gold-by-default one; a Classic Request a Ride build after a Modern build no longer inherits the Modern portal/Muber Eats row top (a file-local state leak that pushed the selection above the Classic request box); Settings leaves an 8px gap between the Connect/Disconnect button and the status lines, and the installed-version line sits above the grey presence footer. UI-only; no wire or saved-variable change.

## 0.19.0-beta.14

- fix round: enabled Modern buttons now use the dimmed-base fill with contrast text (Accent dimmed for primaries, Surface dimmed for secondaries) and hover/pushed tints toward the Accent, while the disabled state becomes a distinct ghost: translucent Border fill, Dim text and a dimmed outline, so enabled and disabled can never be mistaken for each other. The Offer Rides Modern card widens to x 8..1244 so the header divider and row holders end inside it and the portal icons clear the left border. UI-only; no wire or saved-variable change.

## 0.19.0-beta.13

- fix round: the Modern Settings card now starts above the Network heading and the Offer Rides card covers the Portal/Muber Eats headings, their divider and the first icon row (both card tops had a sign error that placed them below the content they frame); every Modern button carries a 1px Border outline so it delineates against the window background as well as card fills; primary buttons pick a black or white label by Accent luminance instead of a fixed white, and the disabled state dims the button's own base color with contrast text; Accept/Decline are 16px tall inside their 22px request rows. UI-only; no wire or saved-variable change.

## 0.19.0-beta.12

- fix round: Modern Request a Ride rows now use the Classic 30px pitch and 26px height with a taller viewport (10 full rows, the most that fits above the request card), and the list width shrinks so the scrollbar stays inside the window; Modern secondary buttons use the darker Surface fill so Accept/Decline and Connect/Disconnect read as buttons on card fills; the Modern Settings card gets 20px above the Network heading and clears the version label at the bottom; Modern Statistics "Per city" subheaders align with the divider. UI-only; no wire or saved-variable change.

## 0.19.0-beta.11

- fix round: Modern Settings is one card for the whole tab with the section headers inside it and no inter-section dividers; the Connect/Disconnect toggle moves from the header into the Settings Network section in both appearances (the header bubble is now status-only); the Modern title is vertically centered in the header bar; disabled Modern buttons dim their texture and label instead of looking enabled; Modern Favorites rows use the remove icon like Classic; Modern Statistics rows and dividers align on one vertical line; the Request a Ride request card shrinks so the manual note no longer clamps against it; the Offer Rides Modern card gets clear top padding over the headings. UI-only; no wire or saved-variable change.

## 0.19.0-beta.10

- fix round: Modern button labels render again (plain buttons now get a font object via `SetNormalFontObject`); the title and dungeon swirl share one placement inside the window in both appearances; the Classic header bubble is borderless and fits the 24px title band, and the Connect/Disconnect button anchors by its right edge to the bubble instead of running off the window. The Offer Rides Modern card now covers the header divider and stops above the window bottom, and Modern Settings regains filled section cards. UI-only; no wire or saved-variable change.

## 0.19.0-beta.9

- : Modern headings now use Title Case ("Mage", "As a Driver", "Network"), matching Classic, instead of ALL CAPS. UI-only; no wire or saved-variable change.

## 0.19.0-beta.8

- fix round: Appearance "Default" is now "Classic" and Theme "Classic" is now "Default" (the default combination is Classic appearance with Default theme); Theme "High Contrast" is now "Dark" and the old Dark palette is removed. Saved names migrate on load; a saved "Dark" now reads the High Contrast tokens. No wire change.
- fix round: one status bubble in the top-right header in both appearances (presence dot inside, "Connected (N drivers)" / "Disconnected" / "Paused"), with the Connect/Disconnect button beside it on every tab; the duplicated Request a Ride status row is gone. Modern button text now renders (colored after SetText, when the button creates its label), Modern headers are gold again, stray Modern dividers are removed, and the Request a Ride/Favorites/Offer Rides/Statistics Modern geometry now matches Classic pitches and keeps its boxes and dividers inside their cards. UI-only; no wire change.

## 0.19.0-beta.7

- : the Sidebar, Cards and Split layouts from are removed; only the Standard layout remains. The Layout picker is gone from Settings (Appearance and Theme remain), and a saved layout from no longer changes the window. No wire or saved-variable change; the Modern appearance is unchanged.

## 0.19.0-beta.5

- fix round: Modern buttons now show their labels (secondary flat buttons, tab labels and the status pill color their text from the theme), the Request a Ride driver line and Request Portal button sit inside the request card, the Statistics ride-history header sits inside its card, and the Offer Rides free check aligns with the default-price row. UI-only; no wire change.
- : the Light theme is removed and Classic is restored with its original pre-rename palette (full-brightness frame art, original panel and row fill alphas), so Default appearance with Classic reads like the pre- window. Saved Light becomes Classic; saved pre-rename Classic stays Dark. No wire change.

## 0.19.0-beta.4

- hotfix: Modern startup crashed on the primary Request Portal button. Buttons have no SetTextColor of their own on this client; the text color now goes through the button's FontString (GetFontString). UI-only; no wire or saved-variable change.

## 0.19.0-beta.3

- hotfix: switching Appearance to Modern crashed building the first flat button. Modern buttons now use the Button state-texture APIs (white8x8 asset, recolored via Get*Texture) instead of a child texture on a "PUSHED" layer, which is not a valid draw layer on this client. UI-only; no wire or saved-variable change.

## 0.19.0-beta.2

- Phase 2: Appearance Modern now restyles the whole window in Standard layout: a flat surface shell with a header bar, a read-only status pill mirroring the Request a Ride status row, flat buttons and raised cards, uppercase Accent headers, and a three-band Request a Ride filter stack with 36px rows; Favorites, Offer Rides, Statistics and Settings take their Modern geometry too. The Dark theme is darkened so Dark and Light read as opposites instead of two shades of the same art. No wire or saved-variable change; Layout is still Standard only, other layout values rebuild with the Standard arrangement for now.

## 0.19.0-beta.1

- Phase 1: the Settings Appearance section now has three dropdowns - Appearance (Default, Modern), Theme (Dark, Midnight, Warm Tavern, High Contrast, Light) and Layout (Standard, Sidebar, Cards, Split). Only the axes are in place: Dark is the renamed Classic theme, Light joins the palettes, and picking a value rebuilds the window; the Modern skin and the Sidebar, Cards and Split layouts land in the following phases. Saved variables: schemaVersion 21, new settings.appearance and settings.layout, saved theme "Classic" upgrades to "Dark". No wire change.

## 0.18.0-beta.10

- feedback round : request Accept and Decline follow the row text again, Accept 12px after the label, instead of a fixed x. UI-only; no wire or saved-variable change.
- The playtest seed now offers free and mixed Muber Eats: Borin Stone (free food), Mogul Rex (free water), Pippa Vale (free food, priced water); the SavedVariables seed leaves both eats price boxes empty so checking "free Muber Eats" flips both kinds to FREE (). Seed builds only.

## 0.18.0-beta.9

- feedback round : the food and water price boxes align with the Muber Eats default price box (x=762). UI-only; no wire or saved-variable change.
- The Diagnostics section shows the installed version at the bottom, with a suitable label and no text clipping.
- The playtest seed adds a worst-case request row (25-char customer, Thunder Bluff, 9.99g portal, both eats at the price cap, Total: 29.97g) so the fixed request-button position can be judged . Seed builds only; no wire or saved-variable change.

## 0.18.0-beta.8

- feedback round : the Request a Ride Zone column tightens from 210 to 200px, the portal cells shift to 448, and the cell price gap narrows from 4 to 2px. UI-only; no wire or saved-variable change.
- feedback round : the request Accept button sits at the worst-case row width (610px) instead of 620, so the buttons hug the longest possible request. UI-only.
- feedback round : the Muber Eats default price box and free checkbox move right so the "Default price" label and the green FREE marker no longer overlap them. UI-only.
- The Favorites zone line widens to the name column width so zone names stay on one line.
- The playtest seed set grows from 5 to 14 listings so the Request a Ride list scrolls in playtests . Seed builds only; no wire or saved-variable change.

## 0.18.0-beta.7

- Playtest seed builds : a seed build auto-applies the playtest seed set on login (via the `playtestSeed` SavedVariables flag written by `tools/seed.lua`) and re-applies it with `/muber seed` when the listings expire. Seed code ships only in prerelease seed builds the maintainer explicitly requests; `tools/package.lua` strips it from every other package and both gates refuse a seed build for a final version. No wire or saved-variable behaviour change in clean builds.

## 0.18.0-beta.6

- feedback round : request rows show the total gold price (portal plus requested food/water) before fixed-position Accept/Decline buttons, and the automatic friendly whispers now state that total. UI and whisper text only; no wire or saved-variable change.
- feedback round : the free checkboxes move right to clear the green FREE labels, and the Muber Eats default/free line moves up to sit one gap below the water row, mirroring the portal default line. UI-only.

## 0.18.0-beta.5

- feedback round : the Request a Ride Zone column is sized for a 32-char zone name ("Stranglethorn Vale" no longer barely fits) and the Note column tightens. UI-only; no wire or saved-variable change.
- The rune motif is hidden : the build and theme tokens stay in place for future use, but the window no longer draws it. UI-only; no wire or saved-variable change.
- Requests show a green FREE instead of a golden 0g, and each requested food/water shows its price (gold or FREE) . UI-only; no wire or saved-variable change.
- Offer Rides: a 0 default price shows FREE instead of the golden "g"; checking "Free portals" sets the default price field to 0 and restores it on uncheck; Muber Eats gains a default price and a matching "Free Muber Eats" checkbox . Empty Muber Eats price boxes now fall back to the eats default instead of reading free. Additive saved-variable fields (schema 20); wire shape unchanged.
- The playtest seed lines are generated by `tools/seedlines.lua` and linted by `tools/check.lua` (byte-equality with the skill file plus sandbox execution) .
## 0.18.0-beta.4

- feedback round (): the Request Portal button stays hidden until a driver is selected; the Request a Ride table columns reclaim space so the "No rating" text and the Favorite header no longer clip and notes stay on one line; the rune background now draws above the window art at 0.30 alpha in every theme. UI-only; no wire or saved-variable change.
- Offer Rides offer rows : a price of 0 shows FREE in place of the "g" suffix (the box stays editable and never dims), and the food/water and default-price inputs align on the row centre with their checkboxes. UI-only; no wire or saved-variable change.
- The Favorites tab gains a filter row : search by character name, Online only, Offering only, and a Rating select. UI-only; no wire or saved-variable change.
- The playtest seed lines are linted by `tools/check.lua` .
- The Main Frame header row carries the dungeon swirl icon in front of the "Muber - Mage Uber" title . UI-only; no wire or saved-variable change.

## 0.18.0-beta.3

- Request a Ride request box feedback round : the Muber Eats column sits directly right of the portal rows, the Request Portal button rides the driver line at the top of the box, a driver offering neither Food nor Water gets a "No Food/Water offered" note, and the Latest request and rate-the-ride rows sit clear below the portal rows. Picking a city filter preselects that city whether the filter or the driver is chosen first. Driver rows now select on any left click (including city icons); right-clicking a row opens a Whisper context menu. Ratings show the average only, with no ride count. UI-only; no wire or saved-variable change.
- The available mages table now shows Food and Water as icon-plus-price cells in the Portals column, packed after the offered portals . The Note, Rating and Favorite columns shift right to make room; notes still render in full. UI-only; no wire or saved-variable change.
- The rune background motif fades in at 0.30 alpha in every theme, including Classic . UI-only; no wire or saved-variable change.

## 0.18.0-beta.2

- The Request a Ride request box is now a two-column checkbox list : portals run top to down under a gold "Portal" heading as `<checkbox> <icon> <City> (<price>g/FREE)`, Food and Water run the same way under a gold "Muber Eats" heading, split by a vertical hairline. Checking a portal deselects the others, and the Request Portal button stays visible but disabled until a portal is checked (food and water alone never enable it). Portals start unchecked for each driver. UI-only; no wire or saved-variable change.

## 0.18.0-beta.1

- Classic data rows now backfill with a dark neutral at the same alpha the other themes use, instead of bare text . Only the rune layer stays transparent in Classic. UI-only; no wire or saved-variable change.
- "Request again" now hides when the driver leaves the offering list entirely (not-found drop, goodbye, prune), not just when their listing is filtered or expired . UI-only; no wire or saved-variable change.
- The Request a Ride search filters as you type instead of only on Enter or focus loss . The search text is still session-only and never saved.
- The request box packs the Muber Eats checks left like the portal choices (a lone water check takes the first slot), destination buttons carry their portal code beside the icon, and the Request Portal button shifts right of the widened row. UI-only; no wire or saved-variable change.

## 0.17.0-beta.11

- The Classic theme now backs the select-a-driver box in a dark neutral at the same alpha the other themes use ; its row fills and rune layer stay transparent.
- "Request again" only shows while the driver it was sent to is selected, and never for an accepted request . UI-only; no wire or saved-variable change.

## 0.17.0-beta.10

- The Settings "Theme" label now centers vertically on its dropdown , and section headings get more breathing room above and sit closer to their first row. Control-plus-label centering is now a midpoint-anchor rule in the project layout rules.
- Fixed the Offer Rides status line showing stray hex digits: a theme token carried eight hex digits instead of six, so a color code leaked . The line now reads "Portal Service:".
- The "Usual price: ... (n drivers)" line is removed entirely, along with its benchmark calculation, and the Offer Rides "Accept all" button is gone; requests are accepted one at a time . UI-only; no wire or saved-variable change.

## 0.17.0-beta.9

- All dropdowns now save what you pick : the sound picker, theme picker and Request a Ride filters kept reverting to the default because the menu callback was treated as a method call; picks now stick and the button label follows.
- The Request a Ride search box is no longer saved between sessions , the city filter row reads "Filters:", the search field reads "Search", and the Rating dropdown gains a label.
- Offer Rides moves the portal and Muber Eats block down 48px to free room for twelve request rows instead of ten, and the Offer/Price column headings are unclamped. Settings gains a Theme label centered on its dropdown and uniform 28px spacing between section headings and their rows. UI-only; no wire or saved-variable change (a leftover saved search string is ignored).

## 0.17.0-beta.8

- Themes now skin the whole window as originally planned : the request box gains a soft themed panel fill and themed border, data rows carry a persistent themed fill under the hover, the window gets a drop shadow and a faint themed rune layer, and mage names take the theme's blue. Classic is unchanged (fills and rune layer transparent). UI-only; no wire or saved-variable change.

## 0.17.0-beta.7

- Dropdowns rebuilt on Blizzard's native WowStyle1DropdownTemplate with a MenuUtil radio menu , replacing the hand-built popup: the buttons now look like the client's own dropdowns and close on re-click, click-away and ESC through the Menu manager. UI-only; no wire or saved-variable change.
- Themes now recolor the whole window: the frame's rock background, marble inset and borders take per-theme tints, on top of the existing divider, hover and text tokens. UI-only; no wire or saved-variable change.

## 0.17.0-beta.6

- Fixed a Lua error when opening the window: the dropdown click-away layer was a plain Frame, which rejects OnClick; it is now a Button. UI-only; no wire or saved-variable change.

## 0.17.0-beta.5

- Dropdown art verified against the Forever shipped UI source: the button arrow and row checkmarks now use the same textures the client's own dropdown template uses, instead of an invented arrow path that failed silently. UI-only; no wire or saved-variable change.
- Dropdown popups are single-column everywhere; the Settings sound picker no longer lays kits out two per row. UI-only; no wire or saved-variable change.

## 0.17.0-beta.4

- playtest: theme switching now visibly repaints the window. Dividers, hovers and gold labels read Theme tokens instead of hard-coded literals, so Midnight, Warm Tavern and High Contrast change the whole panel, not only the dropdown. The second grey token (Dim2) is gone; one Dim grey is used everywhere.
- playtest: all dropdowns (Request a Ride price/rating, Settings theme/sound) are rebuilt on Blizzard's surviving primitives - BackdropTemplate backdrop, checkmark rows, FULLSCREEN_DIALOG strata, ESC via UISpecialFrames - and close on select, re-click, click-away and ESC, retaining the value. The UIDropDownMenu API is removed on WoW Forever, so its layout is reproduced rather than called.
- playtest: the MuberNet status row moves back to the left; Request a Ride checkbox labels center on their checkboxes; the search box submits on Enter.
- playtest: Offer Rides rows center every element on the row icon (city label, "(unlearned)", Offer check, price, "g"/FREE), the Muber Eats column gains Offer and Price headers, and the away-note preset is removed completely. Settings drops the 202px reservation under the sound picker. UI-only; no wire or saved-variable change.

## 0.17.0-beta.3

- Removed the "(advertised ...g)" and "(usual ...g)" notes from Offer Rides request rows, with the underlying customer-usual-price memory (`MuberDB.customerPrices`) and the `advertisedPrice` stamp on incoming requests. The claimed price still shows; the advertised-price concept itself (what a rider pays, the market benchmark) is unchanged. Saved variables: the `customerPrices` root is no longer created; existing saves keep the inert table until overwritten.
- Removed the "On Muber" presence-directory entries from Statistics; the section is now ride history only (plus the "Today" line). UI-only; no wire change.
- Packet-driven UI refreshes now coalesce through the same 0.2s window as channel events instead of repainting every tab per packet; a burst of presence, beacon, booking and channel packets flushes once. Behavior only; no wire or saved-variable change.

## 0.17.0-beta.2

- playtest: fixed the Request a Ride Lua error when a driver with a market benchmark was selected; the selected-driver line now builds in one pass.
- playtest: the Request a Ride tab returns to a single-row table with its column headers, grouped under "In your zone" and "Elsewhere". Price and rating filters are dropdowns, the search field has a label, and all filters sit in one row. UI-only.
- playtest: Favorites rating placeholders no longer wrap or clip, and Unknown zone, unrated ratings and "Not Offering" share one palette grey. UI-only.
- playtest: the Theme label fits, and picking a theme rebuilds the window live (keeping the Settings tab) instead of waiting for a /reload. UI-only.
- playtest: the Request a Ride status row moves together to the top-right and reads "Connected N drivers"; Offer Rides shows Requests above the offer form and counts enabled portals in the state line; Settings gains gold section headers with reserved space under the sound picker; Statistics shows acceptance rate and average price earned. UI-only; no wire or saved-variable change.

## 0.17.0-beta.1

- to : combat lockdown hardening. Auto-invites defer until combat ends, channel hiding defers out of combat, and refreshes coalesce and defer their tab pass in combat. Behavior only.
- to : addon messaging reliability. Hard-fail counting uses a sliding 60-second window, TargetOffline never trips listen-only, and state and freshness advance only when a send is actually accepted. Behavior only.
- to : built-in color themes (Classic, Midnight, Warm Tavern, High Contrast) selectable in Settings, plus shared layout tokens with golden-geometry tests. UI-only; no wire change.
- to : the auto-join switch now gates every automatic join, rider heartbeats rotate past the first 24 names, incoming request bursts throttle per sender, and whisper listings stay requestable for the full whisper TTL. Behavior only.
- to : payment crediting only matches deltas within 50-150% of the agreed price, preferring the closest booking, and portal row state changes gate on combat. Behavior only.
- : the Request a Ride tab lands on the draft layout: 60px two-line driver cards grouped under "Here now" and "Elsewhere", name/zone search, a price filter, and arrow-key navigation. UI-only.
- : a market price benchmark in the request box, batch accept, ride history and an "on Muber now" directory in Statistics, distinct accept and request sounds, and a same-zone-only filter. Behavior only.
- : each customer's usual price is remembered and flagged when a request departs from it, plus favorites-first and rating filters in Request a Ride and a per-day Stats bucket. Saved variables gain `customerPrices` and `statsByDay` roots (no schema bump).
- : rating beacons now carry the review count as field 12, shown beside the average ("4.3 (12 rides)"). Additive wire change; older clients ignore field 12.
- : an Away-note preset swaps the driver note in one click, and the Request a Ride tab can request the latest ride again. Behavior only.
- : heartbeat jitter is drawn once per due time, presence only counts an explicit active flag, and malformed or over-long packets are rejected instead of truncated. Behavior only.

## 0.16.0-beta.7

- : the request box's golden "Select Portal and optional Services:" label now shows only while a driver is selected, instead of sitting above an empty choice area. UI-only.
- : the Favorites rows never render blank: an offline driver shows "Unknown" for zone and rating, the name header reads "Mage/Zone", and an online driver without a rating shows a greyed star beside "(no rating)". UI-only.
- : the Offer Rides icons re-harmonize to 24px (from 's 28px) with tighter spacing; the row labels, price controls, food/water rows and the note row shift left to match. UI-only.
- : the Request a Ride request box renders a Food/Water price of 0 as the soft-green "FREE" the portal prices use, instead of a plain white "free". UI-only.
- : the Rune of Portals count tiers by colour: dusty-rose red at 0, the shared gold at 1-3, white at 4+. UI-only.

## 0.16.0-beta.6

- : the Request a Ride portal cells tighten again (pitch 68 to 62), the tightest spacing that still fits three "FREE" prices. UI-only.
- : hovering a Request a Ride portal icon now shows the city name as a tooltip. UI-only.
- : clicking a mage name in Request a Ride or Favorites opens a whisper with that mage. UI-only.
- : the request box gains a golden "Select Portal and optional Services:" row under the mage name, with the box contents shifted down to make room. UI-only.
- : the Favorites mage name column widens to the Request a Ride width so 25-character names no longer truncate; the rating, note and Remove columns shift right with it. UI-only.
- : the Favorites status block is reworked: the online/offline text is gone (the presence dot carries it), the rating moves to the first row and the offering status to the second under a new "Rating/Status" header, and "Not Offering" renders explicitly. UI-only.
- : the Request a Ride city filter buttons carry their portal-code labels (ORG/UC/TB) beside the icons, aligned on the row. UI-only.
- : the Offer Rides icons harmonize to one size (28px) with consistent left-alignment and 10px icon-to-label spacing; the Default price and Driver note labels sit on the city-name column and the food/water rows shift right with the wider spacing. UI-only.

## 0.16.0-beta.5

- : 25-character driver names now render on one line in Request a Ride. The name column widens to the real cap and word wrap is off, so max-length names no longer fold onto two lines. UI-only.
- : the Request a Ride and Favorites data cells left-align with their column headers; the rows used to sit right of the headers inside the scroll frame and the Favorites name block further off, and the Favorites favorite icon moves to its column's left edge. UI-only.
- : the Request a Ride portal cells tighten (pitch 76 to 68), removing the dead space between portals. UI-only.
- : a data change now repaints every tab instead of only the visible one, so no tab shows stale rows until you switch to it. UI-only.
- : the gold "g" price suffixes in Offer Rides render in the shared gold instead of white. UI-only.
- : the driver note and Favorites note fields size to the 48-character cap (360px) instead of running the full tab width; the Favorites Remove column shifts left with the shortened field. UI-only.
- : the Offer Rides icon sizes harmonize (portal rows 28px, every other icon 24px) and the Requests separator gains a 6px gap above and below. UI-only.

## 0.16.0-beta.4

- : Muber pauses all network traffic inside dungeons, raids and battlegrounds. While paused the client stays joined to MuberNet, the Request a Ride tab shows a yellow "Paused - Disabled in Instances" status line instead of the connection state, and traffic resumes automatically on leaving. No wire or schema change.

## 0.16.0-beta.3

- : the Request a Ride name column fits Forever's real name cap. The column assumed a 12-character name cap, but character creation caps each name field at 12 letters, so display names reach 25 characters; the column now fits the full 25 and the zone, portal, note and rating columns shift right with it. UI-only.
- : the request chime list is reworked. The picker's 29 sounds are replaced with 19 curated classic-era notification kits (party invite, ready check, raid warning, PvP queue, quest complete, map ping and friends); the default stays the party-invite chime and a saved sound outside the new list falls back to it. No wire or schema change.

## 0.16.0-beta.2

- : the request chime becomes selectable. The Settings tab (Mages) gains a sound picker with 29 in-game sounds and a Play audition button; the pick persists per character and the new-request chime plays it. Saved-variables impact: schema 19 (new `settings.requestSoundKit`); no wire change.
- : the Request a Ride columns rebalance so driver notes never truncate. The name column fits the 12-character name cap, the note column widens to the 48-character wire cap, and the portal and rating columns tighten against it. UI-only.
- : the Request a Ride filter row (Filter label, All and the city buttons) left-aligns with the table headers instead of indented. UI-only.
- : the Request a Ride Connect/Disconnect button keeps its connected-state position when the status reads "Disconnected", so it no longer jumps between states. UI-only.
- : the Offer Rides request rows centre their text and Accept/Decline buttons on the 22px row inside the hover highlight. UI-only.
- : the Favorites tab carries a "Remove" column header over the remove icon. UI-only.
- : the Rune of Portals header name carries a colon, matching the addon's label convention. UI-only.

## 0.16.0-beta.1

- : fixed the duplicate favorites bug. A save keyed favorites by display name while the toggle keys by name, so one driver could show two rows and the first could not be removed; on load the favorites now merge under the name key, keeping any note. Saved-variables impact: schema 18 (new `settings` table); no wire change.
- : the Network tab becomes Settings and carries three persisted switches: the party-invite chime on a new portal request (built for Mages only), automatic MuberNet join on login (the manual Connect still works) and the minimap button visibility. Saved-variables impact: schema 18; no wire change.
- : accepting a portal request now invites the requester after the confirmation whisper, so the rider gets the invite and the terms together. No wire or schema change.
- : all body text raises to the header font size; no text renders smaller than a table header anymore. UI-only.
- , : the Request a Ride tab rework. A gold "Filter" label names the city filter row; the status label and value auto-size so the gaps read tight; the driver note moves into a Note column between Portals and Rating instead of the line above the request box. UI-only.
- , : the Offer Rides rework. The pending-request count reads as a gold "(N)" beside the tab label instead of a red corner badge; the header names the rune ("Rune of Portals", count white or dusty-rose at zero); the request rows' Accept/Decline buttons travel with the request text instead of pinning to the right margin. UI-only.

## 0.15.0-beta.14

- : fixed the window-open crash (bad argument to SetColorTexture). The gold selection underline and the selection borders now index the gold color components explicitly instead of unpacking them in a non-tail position, which Lua truncates to a single value and the client rejected. The window opens and the gold underline and borders draw. No wire or schema change.

## 0.15.0-beta.13

- : fixed the "Couldn't open .../Media/Star.tga" login error. The TOC no longer lists the bundled media (the Forever client's TOC loader cannot open a non-Lua entry); the star and remove icons ship through the release packager and still render. No wire or schema change.

## 0.15.0-beta.12

- : the Request a Ride rating column rework. An unrated driver's row shows the rating star dimmed grey beside a "(no rating)" label instead of rendering nothing, so the column never has a blank cell mid-list; rated rows are unchanged (gold star + one-decimal average). UI-only, no wire or schema change.

## 0.15.0-beta.11
- : a text correction to . The driver-note and favorite-note tooltips said 64 characters but the cap is 48; they now say 48, and the wire comments left stale by the realm drop and the note-cap change are refreshed to match. No behavior change - the caps were already correct in ; this fixes the text and comments.

## 0.15.0-beta.10
- : the wire tightens. The realm field is dropped from every packet (beacons, hello/goodbye, discovery queries, offline pings, portal bookings and ratings); zone names cap at 48 characters, the driver note at 48 (was 64), and gold prices at 9.99 (was 1,000,000), with the price and note input boxes shrunk to match. Wire impact: breaking - the protocol version bumps to 2, so a or earlier client cannot exchange packets with .

## 0.15.0-beta.9
- Request a Ride listings now carry a Rating column: each driver's average score (star + one-decimal average) rides in the listing row for every user, not only the favorites they track. A driver with no reviews yet shows no star. No wire or schema change (the rating already rides beacon field 12).
- Offer Rides header shows the Rune of Portals bag count with the item's own icon at the top-right, read live and guarded (a failed read degrades to 0 with no icon). No wire or schema change.

## 0.15.0-beta.8
- : every table header in every tab renders at the golden status font size (#ffd100, GameFontNormal) with a 6px gap between the header divider and the first data row (the Offer Rides table and its free/default, note and request bands shift down with it); every gold/price amount renders in the shared selection gold; selectable data rows (Request a Ride listings, Offer Rides requests, Favorites) share the white hover highlight; offline presence draws Blizzard's red DND circle instead of grey. No wire or schema change.
- : the Request a Ride status row reads as a golden "MuberNet Status:" label, the state value ("Connected - N Drivers offering" / "Disconnected") and a Connect/Disconnect toggle moved from the Network tab to sit right of the indicator; the Request a Ride list gains a Favorite column header, row text centres vertically on each row, and the "Rate the ride" row moves inside the bordered request box, which grows to contain it. No wire or schema change.
- : the Favorites rows carry a 19px presence circle at the Request a Ride status-dot size, a hairline divider between each driver's two-row block and a red offline indicator; the note box aligns with the two-row block. No wire or schema change.
- : the Statistics city rows align with the icon column (the hand-computed indent is gone), each row icon centres vertically on its label, and the "Per city:" subheader left-aligns with the icon margin. No wire or schema change.

## 0.15.0-beta.7
- : favorites rows become two rows - presence circle, mage-blue name and green/red Online/Offline label on line one; current location, star rating and a green Offering indicator on line two (each hidden when unknown) - and the note column moves closer to the name. Wire: the driver beacon carries the average rating as additive field 12; older clients ignore it and newer clients hide the rating against them. No schema change.
- : every Statistics row carries its own icon (faction portal atlas, coin, star, conjured food, note, green status circle; city rows the city portal icons), and the per-city tables always list every city of your own faction, zero rows included - a Horde client never sees an Alliance city. No wire or schema change.
- : a tab refresh failure is contained and attributed: a failing badge or tab refresh prints one diagnostic naming the tab instead of surfacing from the control you clicked (the star-click error was not reproducible in the shipped code; this contains and attributes any residual failure). No wire or schema change.
- : mage names render in mage blue (#3FC7EB) in every list: Request a Ride rows, the selection label, the latest-request line, Offer Rides request rows and Favorites rows. No wire or schema change.

## 0.15.0-beta.6
- : seven playtest tweaks: Offer Rides rows gain a 4px gap (36px pitch, the lower bands shift down with them), the request box loses its dark fill and takes the hairline border color with its content inset 12px, the Request Portal button hides entirely while no mage and portal are selected, the Request a Ride empty-state message uses the larger highlight font, the Network Help button's tooltip names the command help, and "Portal casting, grouping, and payment remain manual." moves from the Network footer to the bottom of Request a Ride. No wire or schema change.
- : the Favorites tab becomes a table: gold "Mage" / "Note" column headers over a hairline divider, aligned columns, and a right-edge remove icon (new bundled `Media/Remove.tga`) replaces the plain text button (revises ). No wire or schema change.
- : the Statistics tab becomes two tables: "As a Driver" / "As a Rider" gold headers over hairline dividers, and a coin icon marks every row that states a gold amount. No wire or schema change.
- : the tab strip swaps Favorites and Offer Rides, now reading Request a Ride, Offer Rides, Favorites, Statistics, Network. No wire or schema change.
- : the rating stars use an original golden star bundled at `Media/Star.tga`, replaceable later by dropping a file at the same path; the FDJ-style star's texture was unlicensed, so Muber draws its own. No wire or schema change.

## 0.15.0-beta.5
- No player-facing changes and no wire or schema changes: a maintenance release that restructures internals (the not-found correlation moves to `Core/Net/NotFound.lua`, the test harness and network tests split into part files) and tightens the steering docs; behavior is identical to <version>-.

## 0.15.0-beta.4
- No player-facing changes and no wire or schema changes: a maintenance release that restructures the codebase (per-tab UI files, per-area test files) and slims the docs; behavior is identical to <version>-.

## 0.15.0-beta.3
- : the main window grows from 860x600 to 1280x720 (content 1252x644) and every tab realigns to it: the lists widen to 1228px, the Request a Ride columns spread (Mage 290, Zone 180, the portal column at 496), the Request a Ride list viewport grows 262 to 340, Offer Rides gains a column divider at x=620 with the Muber Eats block shifted right of it and the driver note box stretching to the right margin, the request rows right-align their Accept/Decline buttons, and the Statistics columns split at x=640. The generic widget factories (buttons, headers, selection borders, numeric and text edit boxes) move to `UI/Widgets.lua`, and a new boxed-panel factory lands there for . No wire or schema change.
- : the Request a Ride tab's "Request a portal from <mage>" section sits in a bordered box per the draft: a dark fill (#1f1a13) with a 1px border (#5a4a2a) spanning the selection header, the destination buttons with prices, the Request Portal button, the Muber Eats row and the latest-request line; the rate row stays outside the box. The box is always shown, since the section always carries the no-selection hint. No wire or schema change.
- : favorites rows carry a plain text "Remove" button (74x22) at the row's left edge, replacing the 20x20 chocolate-box icon that was hard to hit and read as a toggle; same remove write and a per-row tooltip. The chocolate box stays as the Favorites tab icon and the Request a Ride-row favorite toggle. No wire or schema change.
- : favorites overflow is answered with the existing scroll frame (rows are created on demand, wheel scrolling, clamped offsets); the resize grows the viewport 262 to 620, showing 20 rows, and a regression test pins the scroll behavior so a future layout change cannot silently drop it. No wire or schema change.
- : the main window steps up from HIGH to DIALOG strata and the minimap button from MEDIUM to HIGH, so other addons' frames and minimap-cluster buttons stop covering Muber. No wire or schema change.

## 0.15.0-beta.2
- Status line: the Request a Ride tab's presence circle now anchors RIGHT-to-LEFT on the status text (the text's LEFT edge midpoint is the label's vertical centre), so the 19px circle stays vertically centred on the text at any font height. The previous hand-computed TOPLEFT offset assumed a taller line than `GameFontNormal` has, so the circle read slightly low against the text (maintainer playtest finding on <version>-). No behavior, wire or schema change.

## 0.15.0-beta.1
- : both portal tables carry yellow column headers (#ffd100, the same gold the selection borders use) with a hairline divider before the data rows: Request a Ride reads Mage / Zone / Portals (the "Driver" header renames to "Mage"), Offer Rides reads Portal / Offer / Price with the "Muber Eats" label joining the header band on the right. The Offer Rides rows move down to make room for the band, the row pitch tightens 34 -> 32 so the three-row stack still ends above the free/default line, and the free/default and note rows shift down with it; the Requests section is untouched. No wire or schema change.
- Status line restyled: the Request a Ride tab's presence circle is drawn at the atlas's native 19px (the old 10px draw downscaled it) and vertically centred on the text; the status text uses the larger `GameFontNormal` font at the same height as the Offer Rides offering-state label, so both tabs' first rows line up. Connected text is green (the same colour Offer Rides uses for OFFERING); disconnected stays dusty rose. No behavior, wire or schema change.
- : the rate-the-ride stars start dim (a grey vertex color, not alpha, so the silhouette stays fully opaque) and hovering star N colors stars 1..N back to their natural gold; leaving dims them again. Click-to-rate and the "Rated N/5" readout are unchanged. The star art moved from the button's normal texture to a texture child, because `SetVertexColor` exists on textures, not buttons.
- : the tab strip always fills the window's content width. Each tab takes an even share (`floor((CONTENT_WIDTH - (count-1)*gap)/count)`: 161px for a mage's five tabs, 203px for a non-mage's four), left-aligned from the content's left margin, with the highlight and the gold selection bar resizing to match. The strip is laid out once after the last tab is added, so the mage-only Offer Rides tab simply changes the divisor. No behavior change beyond geometry; no wire or schema change.
- : favorite drivers are local-only. The Request a Ride tab rows gain a chocolate-box toggle (`Inv_valentinesboxofchocolates02`) that marks a driver as a favorite without selecting it, and a new Favorites tab (everyone, between Request a Ride and Offer Rides) lists favorites alphabetically with a private note per driver (64-char cap, Enter/focus-loss commit, Escape restores) and a remove button. Saved under `MuberDB.favorites` keyed by sanitized driver name (schemaVersion 16 -> 17, sanitized on Initialize); nothing about favorites rides the wire. The shared UI helpers and the Favorites tab moved out of `UI/MainFrame.lua` into `UI/Widgets.lua` and `UI/FavoritesTab.lua` to keep the window file under its size cap.
- : unlearned portal rows keep their offer check visible but disabled (the native grey-out) instead of hiding it, per the maintainer's research that CheckButton inherits `Button:SetEnabled` and it works on Forever. The disabled check cannot be clicked in-game; `Services.SetDestination` still refuses a stray click as defense. The stale "CheckButtons have no SetEnabled" comments and the hide behavior are replaced, with the regression test flipped to pin shown-but-disabled. No wire or schema change.

## 0.14.0-beta.6
- (amendment): the free-portals check and the default price move entirely into the left column of the Offer Rides upper zone, default price first (`coin, "Default price" label, box, "g"`, then the check and its label); the right column beside the portal rows now holds only the Muber Eats block. The free state becomes unmistakable on the Muber Eats rows: a checked offer whose price reads free shows a green FREE marker in place of the "g" suffix (typing a price returns the "g", unchecking hides the marker), and the "0 means free" rule is stated in every relevant tooltip - the food and water offer checks, their price boxes, the free-portals check and the default-price box. No wire or saved-data change: the marker only renders what the existing normalization already carries.

## 0.14.0-beta.5
- : the copy rename lands everywhere: "Refreshments" is now "Muber Eats" and "Drink" is now "Water" (UI strings, MuberDB keys, stats counters and code identifiers; the icon filepaths and "Food" are unchanged). Breaking wire change, compatibility waived by the maintainer: the request packet's field 7 codes rename "FD" to "FW" and "D" to "W", so old and new builds do not interoperate on that field (the beacon packet kind "D" is a different letter and is unchanged). No DB migration: the maintainer wipes SavedVariables and no other Muber users exist.
- : the Offer Rides upper zone is two-column beside the portal rows: the Muber Eats block moves to the right column behind a vertical divider that stops above the free/default line; the free-portals check and the default price share one line; the note row and the Requests section run full width, with Requests filling the band below a full-width separator (up to ten visible rows and a "+N more" overflow line past that, the title keeping the true count). The per-portal Reset button is gone: emptying the price box is the one reset path (the box resyncs to the default price) and its tooltip says so. The last-price ("last: Xg") memory is removed entirely ( withdrawn): the box prefills the effective price, custom or default, typing saves it, and clearing restores the default.
- : all four gold price boxes (the portal rows, the default price, food and water) shrink from 52px to 40px, and the portal row reflows around the narrower boxes.
- : the driver note row gains an icon (inv_misc_note_04) at its left margin, the "Driver note" label centers on the input box, and the box stretches to near the tab's full width.
- : the "Set default" button is gone (reversing on the maintainer's explicit call); every price box already commits on Enter or focus loss.
- Wire and schema: the only change is the field 7 rename above (breaking, waived); no protocol version bump and no schemaVersion change - the removed `MuberDB.lastPrices` key is simply ignored if an older save carries it.

## 0.14.0-beta.4
- : the Offer Rides offer rows mirror the portal rows: icon, name, check and price box align to the portal columns, the Default Price row carries a coin icon, and the drink icon is inv_drink_18. The Request a Ride/offer frame-handle collision is fixed too: an offer check no longer steals the Request a Ride selection (pinned by a regression test).
- : the tab strip builds Statistics ahead of Network and the Stats tab is renamed to "Statistics" (the internal tab id stays stats), with the icon swapped to INV_Misc_Note_01. A regression test pins the strip order and the rename.
- : the rider review's star icon is Spell_priest_divinestar_holy, swapped in during the playtest.
- No wire, protocol or schema changes. Development-workflow only: the agent docs were slimmed and reorganized (tracker rows, the checklist moved to `docs/`, skills and the agent guide trimmed), with no runtime effect.

## 0.14.0-beta.3
- : drivers set one global note (max 64 characters) in a new "Driver note" row on Offer Rides; it rides the D beacon's new field 11 (with empty placeholders at fields 9/10 when it rides without refreshment offers) and shows in the Request a Ride tab as a note line under the driver list whenever the selected driver carries one. Enter or focus loss commits (only on change), Escape restores, and the box caps typing at 64 characters; `Util.SanitizeNote` is the writer of record. `MuberDB.note` is the only stored key (schema 15 -> 16). This also fixes the -era collision where the Offer Rides Requests section sat on top of the refreshment rows: the section moved below the note row, and the Request a Ride tab's list viewport shrank 280 -> 262 to free the note line.
- : riders rate their driver 1-5 stars after an accepted ride; the rating rides the existing "S" packet as an additive field and folds into the driver's stats (unmatched ratings are counted, not attributed).
- : mages optionally offer conjured food and drink with their portals, free or priced (offer checks plus price boxes on Offer Rides); riders request them per booking on the Request a Ride tab. The offers ride D beacon fields 9/10 (schema 14 -> 15).
- : a new Stats tab (ledger icon) shows portals requested, accepted, and gold earned - total and per city - in provider and rider sections, backed by `MuberDB.stats` (schema 13 -> 14).
- : when a rider's gold lands for a booking, the rider auto-whispers the amount as a confirmation, thanking the driver and wishing a good ride; unmatched money deltas stay silent.
- Wire changes are additive and one-way compatible within : the D beacon keeps its 8-field shape when nothing new is configured, and old peers ignore unknown trailing fields. Schema migrations 13 -> 14 -> 15 -> 16 run in order.

## 0.14.0-beta.2
- : one driver/rider vocabulary in every player-facing string. Drivers are the mages offering portals, riders are the users who request and use them. The Request a Ride tab's column header, empty state, selection hint and status line, the Scan and city-filter tooltips, the service prints, the beacon failure reason and the diagnostics reports all say "driver" where they used to say "mage" or "provider"; the booking decline reason rides along as free text, so older peers just display it. Branding and class facts keep "Mage" on purpose: the window title, the minimap tooltip, "This character is not a Mage" and "Portal advertising is Mage-only" (which now points at drivers instead of providers).
- No wire, protocol or schema changes: the wire reason strings are free text with unchanged packet shape.

## 0.14.0-beta.1
- : the minimap button's portal icon is lifted 1px inside the tracking ring. 's playtest confirmed the ring reads centered and the enlarged glyph reads good, but the icon mass still sat 1px low; the icon now anchors at CENTER(0, 1) instead of pure center.
- : disabled buttons keep only the native disabled grey-out. The Request Portal button (Request a Ride tab) and the offering toggle (Offer Rides) no longer dim to half alpha while disabled; SetEnabled gating and the click guards are unchanged. This supersedes the SetAlpha wash added with and .
- No wire, protocol or schema changes.

## 0.13.0-beta.10
- Internal release: no runtime, gameplay, or UI changes. The packaged addon behaves exactly like <version>-. The dead-code audit removed nine never-called functions (four in Transport, two in Discovery, three in Util), six write-only state fields, and folded five identical faction-code helpers into one Util.FactionCode pinned by a new test. No wire, protocol or schema changes.
- Development workflow only: AGENTS.md documents the local WoW Forever install as reference material, and superseded comment narration was pruned from code and tests.

## 0.13.0-beta.9
- : the minimap tracking ring is re-centered on the button by measurement. 's FDJ-style TOPLEFT(-1, 1) placement leaves the ring hole 1.2px right of the button center, and the icon glyph's mass centroid sits further bottom-left inside the hole, so the ring read off-center and the icon read small. The ring now anchors at TOPLEFT(-2, 1), centering the hole to within 0.2px of the button center, and the icon grows 20x20 to 22x22 (18x18 to 20x20 while pressed). The ring draws as an overlay, so its stroke grazes the enlarged glyph's edge.
- : the outdated-version warning now points at CurseForge and reads "Muber Version <new> is available (you have <old>). Update on CurseForge." instead of "Ask them for the latest version." The messaging model is unchanged: only bare X.Y or X.Y.Z versions participate, so suffixed beta builds stay dormant.
- : the Request a Ride tab's Request Portal button is no longer actionable without a selection. With no offering mage and portal selected it dims to half alpha and disables; clicking it does nothing, and selecting a mage and portal enables it. Forever cannot show tooltips on disabled buttons, so the dimmed state shows no tooltip.
- : the Offer Rides "Default price" row gains a "Set default" button beside the price box's "g" suffix. It commits the typed text exactly like Enter or focus loss (only when the text changed, and only when the price was accepted), so Escape and the focus-loss path stay consistent. Enter and focus-loss behavior is unchanged.
- : the Network tab gains one network toggle button, first in its button row ahead of Network Test and Help. Connected, it reads "Leave MuberNet" and leaves the channel for real (presence stops, offering stops, and nothing re-joins behind your back); disconnected, it reads "Rejoin MuberNet" and re-joins with presence re-enabled, while offering stays off until you restart it on Offer Rides. The label and tooltip flip with the channel state, and the tooltip explains why network presence and portal offering are separate controls. `/muber connect` and `/muber disconnect` now run the same shared code paths as the button.
- No wire, protocol or schema changes: this round is UI, warning wording, and command-path refactoring only.

## 0.13.0-beta.8
- : the outdated-version warning now follows ForeverDungeonJournal's messaging model. Only a bare "X.Y" or "X.Y.Z" version participates in the version exchange, so a beta (suffixed) build such as <version>- is dormant by design: it neither announces nor warns nor answers, and peers ignore its announcements. The check activates on bare release versions; while Muber ships suffixed betas it stays quiet, which is the intended behavior.
- : the exchange no longer ping-pongs. Only the newer peer answers an older peer's announcement, with a jittered re-broadcast of its own version (1-5s); the older peer warns once per peer and version and never replies; same-version peers stay fully silent. 's session-scoped reply dampener is gone because the newer-only rule removes the ping-pong at the source.
- Unchanged: the 3-day per-peer warning memory with keep-alive refresh, the login scan that prunes and re-warns (it now also prunes unparseable records), the 8s-after-login broadcast, the roster-growth broadcast, the 10s throttle, and the disconnect / network-disabled gates. No wire or schema changes: the "V" packet is byte-identical to 's, so the versions interoperate on the channel; a peer still applies its older rules to a bare version it hears.

## 0.13.0-beta.7
- : the minimap button is rebuilt on the ForeverDungeonJournal construction: a 20x20 background disc plus a 20x20 icon child drawing the faction portal atlas, inside the existing 54x54 tracking ring, with geometry that compensates for the ring art's off-centre canvas - 's ring still read off-centre over the icon. The icon also shrinks slightly (20x20 to 18x18) while the mouse button is held and springs back on release, like the other minimap icons. The hover glow and the saved per-character angle are unchanged.
- : the addon-list icon is now the `dungeon` minimap atlas (Blizzard's dungeon marker) instead of `portalblue`, the closest pinnable Blizzard asset to the map-addon dungeon swirl. A TOC icon change needs the AddOns copy reinstalled and a full client restart (not `/reload`) to show.
- : the main window shows exactly one close button again, and this time the right one. / hid the template's close button and drew the addon's own at TOPRIGHT(-5, -5), the wrong place for the inset frame; the addon now draws no close button at all and wires the template's default CloseButton with the combat gate and tooltip.
- : the Offer Rides "Default price" row is restacked per the playtest: the label sits above the price box (with the "g" suffix) instead of beside it, so the row reads aligned.
- : `/muber disconnect` now leaves MuberNet for real. The client leaves the channel and sets a persistent disconnected flag that nothing re-joins behind your back (the 5s maintenance ticker and the send-retry used to re-join right after the disconnect), the status circle stays grey, and listings stop advertising. `/muber on`, `/muber connect`, `/muber join` and the Start offering button re-join through a clean reconnect that also clears the automatic retry throttle.
- : Muber now warns about outdated versions on the network, modeled on ForeverDungeonJournal's version check. Peers on MuberNet exchange a new "V" packet carrying the addon version (broadcast 8s after login and when the group roster grows, throttled to one per 10s); a client that hears a strictly newer version prints a one-line warning naming both versions, once per peer and version, remembers that peer for three days (`MuberDB.versionNotified`, schemaVersion 13) and answers with its own version on a jittered 1-5s delay. Re-hearing the same version keeps the memory alive without re-warning; a version change re-warns once. The traffic stays off while disconnected or with network presence disabled. Wire-compatible: older clients drop the unknown kind silently.
- : portal requests no longer carry a separate "your offer" step. The rider's "Your offer" box is gone and the request carries the listing's advertised price, full stop; the per-city last-price memory stays mage-only. Wire-compatible for one cycle: R messages that still carry the old tip field keep parsing.
- : prices below 1g can be set and displayed. Any price box accepts `0,50g` or `0.50g` (comma or dot as the decimal delimiter); prices render with at most two decimals ("0.50g") while whole numbers stay plain, and the last-price memory keeps its decimals. Wire degradation, stated explicitly: -or-older clients drop decimal-priced portal entries from a newer client's summary (integer prices are unchanged), so old peers see fewer portals rather than breaking - one release cycle.
- : bookings now carry a short friendly auto-whisper. When you request a portal, your client whispers the offering mage "Hi! I'd like a portal to <city>. Happy to pay <price>g."; when the mage accepts, the mage whispers back "Sure! Portal to <city> for <price>g." Both are plain chat whispers, so non-Muber peers read them too, and both are skipped cleanly (not deferred) while chat messaging is locked down.
- Internal: the booking-response failure line no longer prints a stray "nil" (a leftover undefined interpolation from the initial commit).
- Wire and schema: one new channel packet kind ("V") and one additive SavedVariables field (`MuberDB.versionNotified`, schemaVersion 13). The R message's field 3 changes meaning and price summaries may carry decimals ; both stay wire-compatible with the previous version for one release cycle as described above.

## 0.13.0-beta.6
- Internal release: no runtime, gameplay, or UI changes. The packaged addon behaves exactly like <version>-; the only code difference is the removal of the orphaned `MinimapButtonIcon` constant and its re-export (its last consumer went with the LibDBIcon path in <version>-); the render facts it carried stay in the development knowledge.
- Development workflow only: added the muber-playtest agent skill (the in-game verification loop) and pruned the obsolete checklist rows the fix rounds superseded.

## 0.13.0-beta.5
- : the minimap button's tracking ring now copies ForeverDungeonJournal's geometry verbatim (a 54x54 ring at TOPLEFT(-1, 1) on a 31x31 button), fixing the ring that sat off-centre over the portal icon in with a black strip beside it. The hover glow and the saved per-character angle are unchanged.
- : the main window shows exactly one close button again. The window template's duplicate X at the top right is hidden; the addon's own combat-gated close button stays.
- : the window content now spans the full width. The Scan button moved onto the city filter row (right-aligned), the mage list, Offer Rides rows and separator, the request rows and the Network text all run to the right edge, and nothing overlaps in any of the three tabs.
- : the minimap button's default position is bottom-left (default angle 225), matching the other addons' default. Characters with a saved angle keep it until `/muber minimap reset`, which then applies the new default.
- : Offer Rides polish. Unlearned portal rows no longer render an offer check at all, "Start offering" is greyed out and refuses to start while no learned portal is selected, and the "Free portals (all prices 0)" label is vertically centered on its checkbox.
- : the Request a Ride tab's connection indicator is now Blizzard's own presence circle (the friends-frame `friends-status-online` / `friends-status-offline` art, untinted) instead of a bright colored square.
- The status text colors are calmer: the "Not connected" red becomes a dusty rose and the FREE / OFFERING / Accepted greens become a soft green, everywhere they appear. The amber no-portals hint is unchanged.
- No wire, protocol or schema changes. This is a UI and layout change only.

## 0.13.0-beta.4
- : Muber no longer relies on LibStub or LibDBIcon-1.0. The optional grouping path that handed the minimap button to another addon's LibDBIcon library is removed; Muber now always draws and drags its own button, with the centered tracking ring, the hover glow, the per-character saved angle, and a named frame that button-manager addons can list. This drops a fragile cross-addon dependency (it never engaged on the maintainer's client despite WhatsTraining bundling the library) and keeps the addon dependency-free. The minimap button looks and behaves exactly like the own-button path did before; the saved angle in `MuberDB.minimap` is unchanged.
- No wire, protocol or schema changes. This is a UI and dependency change only.

## 0.13.0-beta.3
- : fixed a crash that stopped the main window from opening. In the clickable "last: Xg" label on the Offer Rides tab was a font string carrying a click handler, and the Forever client rejects click handlers on font strings ("script type not supported by this object"). That error aborted the window build midway, so clicking the minimap button or typing /muber threw an error and the window never appeared (the Network tab was never built either). The label's visible text stays a font string and a transparent button layered over it now carries the click and the hover, so the window opens and every tab, Network included, is built.
- : the minimap tracking border ring is now aligned. The ring art is a 64x64 canvas whose visible ring sits up-left of the centre, so 's CENTER anchor pushed the ring about 9px off the icon. It is now anchored to the button's top-left corner, the placement LibDBIcon-1.0 uses, and the ring lands centred on the button.
- : the minimap button now shows the hover glow on mouseover, the same zoom-button highlight LibDBIcon-1.0 applies, matching the other minimap-button addons.
- No wire, protocol or schema changes. Both changes are UI only: the portal-row click target and the minimap button ring and glow.

## 0.13.0-beta.2
- The main window is back to its pre-tabbed 860x600 size: the tabbed build had shrunk it to 560x440, which crowded every column. The relayout stays coherent with the taller window: the Request a Ride tab list shows more rows (viewport 176 to 280px) with the request panel shifted down, the Scan button sits at the right edge, the Offer Rides requests section and the Network status lines breathe wider.
- The Request a Ride tab filter row no longer overlaps: the first city icon button used to anchor at x=28, under the 40px-wide "All" button; cities now start at x=58 and clear it.
- Offer Rides unlearned rows are redesigned per playtest feedback: icon, city name, a separate "(unlearned)" marker (unlearned rows only), and an offer check that is active only when the portal is learned. Unlearned checks are dimmed and mouse-disabled (Forever CheckButtons have no enable/disable method, so the mouse is disabled and the check dimmed; the click guard still refuses any click and prints the guidance line), and hovering the grey name explains the missing spell, because a mouse-disabled check can never show a tooltip on Forever.
- : the own minimap button (the path used when LibDBIcon-1.0 is not installed) now carries the classic 53x53 tracking border ring (`Interface\Minimap\MiniMap-TrackingBorder`, FileDataID 136430, the ring Blizzard's own UI uses for the queue status frame, world map and spec rings), CENTER-anchored on the button, so it matches the look LibDBIcon-1.0 gives its buttons instead of rendering bare art. The LibDBIcon path is untouched.
- : the last whole-gold price set for a portal is now remembered (`MuberDB.lastPrices`, per character). After a reset, the grey default state offers a clickable cyan "last: Xg" next to the "default" label; clicking it re-applies the remembered price through the normal price path (validation, print, broadcast, refresh). The grey box keeps showing the default price, the default-price path records no per-portal memory, and the memory survives resets and `/reload`. Corrupt saved entries (non-number, out of range, unknown portal code) are dropped on load and fractional values floor to whole gold.
- No wire or protocol changes; one additive SavedVariables field (`MuberDB.lastPrices`, no schemaVersion bump: the version is informational and the migration is idempotent). The rest is UI: layout, the portal row interaction, and the minimap button.

## 0.13.0-beta.1
- : the main window is now tabbed: Request a Ride, Offer Rides (Mages only) and Network. Each tab has an icon (map, faction portal atlas, gear), a gold selected bar, and combat-locked switching like the close button. The window always opens on Request a Ride; the Offer Rides tab carries a red badge counting pending portal requests. The old header (status, network, location lines, service note) and footer paragraph move into the Network tab as wrapped help text.
- : the Request a Ride tab replaces the old mage list and destination cycler. Rows show the mage's name, zone, and one icon plus price per offered portal (FREE in green), sorted nearby-mages-first, then cheapest price, then name. A colored status dot reports the MuberNet connection and the live listing count. City filter buttons ("All" plus the own-faction portal icons) narrow the list to one destination. Selecting a row reveals destination icon buttons with prices (gold border on the choice) instead of the old cycle button; the request panel shows the latest outgoing request colored by status. An empty state points at Scan when no Mage is offering.
- : the Offer Rides tab replaces the portal services grid and price section. One row per own-faction portal with an offer check (`UICheckButtonTemplate`, toggled explicitly since Forever's template is pure art), a per-portal price box (grey "default" number with a Reset button, or a white own price), and a grey "(not learned)" row without a price box for unlearned portals. A "Free portals (all prices 0)" checkbox hides the price boxes behind a green FREE label. A default price box commits on Enter or focus loss; the old Free/Paid button pair and "Set default" button are gone. The requests section is titled "Requests (N)" with the pending count. "Start offering"/"Stop offering" replaces the Go Online/Go Offline label.
- : the LibDBIcon minimap icon is repointed from `inv_12_mage_portal` (which an in-game probe on proved the Forever client does not resolve, leaving a question mark for LibDBIcon users) to `spell_arcane_portalstormwind`, the same verified portal art the portal buttons have used since .
- No wire, protocol or schema changes. All changes are UI, the minimap icon constant, and two new service functions (`Services.ResetPrice`, `Services.ListingsForFinder`).

## 0.12.0-beta.1
- : beacon traffic no longer rides logged-out riders. A rider who logs out is forgotten on its goodbye and skipped while in offline cooldown, so a gone rider costs at most one beacon whisper instead of one per heartbeat for up to 330 s after its last heard query. Riders still heard on the channel keep their beacon.
- : goodbyes go only to contacts Muber has heard recently. Toggling presence off now whispers the G goodbye only to verified contacts heard within the last 30 minutes (new `GoodbyeFresh`), not every contact up to 14 days old, which provoked not-found lines from peers who had long since logged out. The channel G broadcast is unchanged.
- : Scan no longer runs a Blizzard /who search; Muber finds Mages through MuberNet and known contacts only. WHO returned every online Mage, almost all without Muber, and Muber could only tell them apart by whispering each one, burning the shared whisper budget (the probe storm). The WHO discovery module, its event and its state are removed; saved WHO candidates expire on their own.
- No wire, protocol or schema changes. All three changes alter only whom Muber whispers to and how it finds Mages.

## 0.11.0-beta.14
- : fix the root cause of leaking not-found lines. Whisper attempts were stamped with the boot clock (GetTime(), seconds since client start) while the not-found correlation compared them against the epoch clock (time(), Unix seconds, ~1.8e9 larger), so the correlation window never matched: no Muber-provoked not-found line was ever hidden and the reactive back-off never ran. This was present since the first release; the "server latency" reading was an artifact of the mismatch, not a measurement. Whisper attempts are now stamped with the epoch clock every reader uses, and the correlation window reverts to 60s (the widening to 180s rested on the misread latency). The test harness now models both clock origins, so a cross-clock regression fails loudly instead of passing in tests and leaking in game. No wire, protocol or state changes.

## 0.11.0-beta.13
- : the not-found correlation window widens from 60s to 180s. playtest data pinned the one remaining leaked line: the not-found response arrived 60-120s after the whisper (server-side latency; the suspect-streak counter bounded it at 120s), so the 60s window had already expired the entry and the line stayed visible. 180s covers the observed tail with margin; the stale diagnostic keeps counting anything that arrives later. The stale-boundary test moves to 190s and a new 90s regression test pins the widened window. No wire, protocol or state changes.

## 0.11.0-beta.12
- : identity fix grounded by in-game probes. Forever's UnitName/UnitFullName/UnitNameUnmodified each return (firstname, surname) as two values, and its realm APIs return empty strings. Util.RealmName() no longer falls back to UnitFullName's second return value, which on Forever is the surname: /muber debug no longer prints "Realm identity: <surname>", and the H/G packet realm field is empty on Forever instead of carrying the surname (wire format unchanged; no receiver ever validated that field). /muber debug now also prints the real geographic identity from GetCurrentRegionName (e.g. "EU"), display-only. Util.PlayerKey() reads both UnitName return values and rejoins them, so the player key covers the full "First Last" name instead of the first name alone. No gameplay, UI, or protocol-structure changes.

## 0.11.0-beta.11
- : Wuber-style defense-in-depth around the probe-whisper network, in three layers. Freshness gate: discovery candidates whose suggestion went stale (over 30 minutes old for WHO and legacy entries, over 2 hours for helper, seed and gossip suggestions) are no longer re-whispered, which removes the probe-storm class where logged-out names lingered in the candidate table. Trusted contacts and directly heard peers are unaffected.
- Escalating not-found back-off: a name that keeps answering "player not found" now cools down for 5 minutes, then 30 minutes, then 60 minutes on consecutive bounces, instead of a flat 5 minutes. Any inbound traffic from the name resets the escalation, and a name quiet for a full day starts over at the short cooldown.
- Runtime calibration of the not-found correlation: if not-found lines keep arriving that match no recent Muber whisper - meaning the hiding and back-off mechanism broke silently again - Muber now notices. Three such lines in a row while probes are flowing trip a suspect flag: automatic portal scans pause for 5 minutes, a warning prints, and `/muber debug` reports the pause and the streak. Manual `/muber scan` still answers during the pause, and lines caused by your own manual whispers (no Muber probe behind them) never trip it.
- No gameplay, UI, or wire changes.

## 0.11.0-beta.10
- : the not-found correlation fix. field data proved the recurring "No player named 'X' is currently playing." lines arrive as plain, readable text with the exact expected wording, yet no line ever correlated with a recent Muber whisper, so the reactive back-off and chat suppression never ran. The name extractor now tolerates UTF-8 curly quotes (in addition to ASCII quotes and no quotes at all), the correlation window widens from 20s to 60s, and the recent-whisper table cap rises from 40 to 60 entries via a named constant. The mismatch diagnostics now split the "no matching recent whisper" counter into three causes: name unreadable (unknown wording or quote characters), no whisper entry for the name, or whisper entry older than the window, so one playtest pins the remaining cause. Not-found lines caused by your own manual whispers (no Muber probe behind them) stay visible by design. No gameplay, UI, or wire changes.

## 0.11.0-beta.9
- investigation diagnostics: `/muber debug` and `/muber nettest` now report every `CHAT_MSG_SYSTEM` line the addon receives, not only the ones detected as secret values. New counters (system lines delivered; not-found-shaped lines with no matching recent whisper) and a 12-line ring buffer (per line: seconds ago, secret/plain verdict, short excerpt when readable) pin down why the reactive not-found back-off never fires in game: the playtest read 0 on both secret counters while the visible lines kept arriving, which the old report could not explain. Secret values are never stored, only the verdict. The suspected-not-found counter is now also reset on login like the others, so a `/reload` cannot leave a stale value beside fresh ones. No gameplay, UI, or wire changes.

## 0.11.0-beta.8
- Internal release: no runtime, gameplay, or UI changes. The packaged addon is functionally identical to ; the only code differences are comments.
- Development workflow only: added the MUB issue-ticket workflow (live issue tracker and per-issue analysis specs), retired the legacy "item N" numbering in favor of ticket ids, and tidied the steering docs and dev tooling.
- The in-game version print now reads `Loaded <version>-`.

## 0.11.0-beta.7
- Muber's own minimap button is now named (`MuberMinimapButton`), so minimap-button managers that collect named frames (such as MinimapButtonButton) list it. Previously the frame was unnamed and invisible to name-based managers.
- The addon list now shows a Mage-portal icon for Muber: the TOC switches from `IconTexture` (a texture path that does not resolve on Forever, leaving the default question mark) to `IconAtlas: portalblue`, which is verified present in the client's atlas data.
- Unlearned portal buttons no longer overflow: the label is a compact grey `Name (unlearned)` instead of the long `[NOT LEARNED]` prefix. The buttons stay enabled (Forever has no `SetMotionScriptsWhileAllowed`, so a disabled button could never show a tooltip) and their tooltip now tracks the learned state; clicking an unlearned portal prints why it cannot be offered.
- Offering portal services and the requests section are now Mage-only: non-mages no longer see the "Your Portal Services" column (portal buttons, price section, requests list) and get a note explaining they can still join the network and request portals from a Mage. The Go Online tooltip is class-aware; the existing non-mage guard in `Services.SetOnline` is unchanged.
- The whisper not-found storm is now bounded addon-side: a trusted peer that never answers a probe gets at most one probe per silent episode (new `SilentProbeLimit`), then is marked offline with reason `SILENT` and a five-minute cooldown instead of being re-whispered every discovery round. Inbound MUBER traffic or rediscovery restores the peer with a fresh probe budget. On Forever the not-found line itself can arrive as an unreadable secret value the chat filter cannot suppress (the "never visible" goal stays parked), so the first line of an episode may still be visible.
- `/muber debug` now prints both secret-line counters (unreadable system chat lines seen, and lines suspected as not-found right after a Muber whisper). They previously appeared only in the network self-test report, which the note did not make clear.

## 0.11.0-beta.6
- The minimap icon is now always 100% visible: the "not offering" alpha dimming is removed. The online state is still communicated by the button tooltip and the frame's status line.
- The main window now uses HIGH frame strata, so other addons' frames no longer cover it.
- The own minimap button now uses the LibDBIcon strata recipe (MEDIUM + level 8), escaping the LOW-strata minimap cluster that covered it half behind the compass ring. When LibDBIcon-1.0 is installed, the library's own recipe governs.
- The portal services grid now creates only the player's own-faction portals, compacted with no empty row or hole for the other faction. The price section and the requests list move up 32px so the right column stays contiguous.
- Diagnostics for the recurring "player not found" whisper lines: `/muber debug` now counts secret (unreadable) system chat lines that arrive right after a Muber whisper. Blizzard's chat-filter wrapper skips callbacks on secret arguments by design, so such lines can never be suppressed addon-side; this counter confirms whether the visible lines are engine-secret. No probing behavior changes yet - the item is parked pending the debug output.

## 0.11.0-beta.5
- The "Available Mages" list is now scrollable: rows live in a `UIPanelScrollFrameTemplate` scroll area and are created on demand, so any listing count (1, 13, 50, 100+) is reachable. The old seven-row `MaxVisibleMages` cap is removed; the scroll offset clamps automatically when the list shrinks.
- Incoming requests moved into a dedicated, titled "Requests" section with a separator line, visually distinct from the outbound services column. Accept/Decline handlers are wired per item at refresh time, so a stale row index can never fire a reply.
- The minimap button is now draggable: drag it anywhere around the minimap edge and the position is saved per character; `/muber minimap reset` restores the default spot. When the optional LibDBIcon-1.0 library is installed the button joins the other addons' minimap buttons automatically; without it Muber draws and drags its own button.
- The AddOns menu now shows a proper Mage-portal icon for Muber instead of the default question mark, and lists it under a new "Mage Services" category.
- During betas the in-game version print carries the prerelease suffix (e.g. `Loaded <version>-`), so the running build can be told apart from the final release.

## 0.11.0
- Fixed the release package: the zip now contains `Muber.toc` at the root of the `Muber/` folder. The packaging script only shipped the files the TOC lists, and the TOC never lists itself, so installed copies had no TOC and the client did not list the addon at all.
- Redesigned the main window: cleaner two-column layout, a close button, and a single Go Online/Go Offline toggle replacing the separate connect controls.
- Added a mandatory minimap button using the faction Mage-portal atlas art; it opens and closes the main window, dims while offline, and is anchored to the minimap without dragging or saved coordinates.
- Portal destination buttons now show their city portal icon next to the label.
- Closing the window (via the close button or the minimap toggle) is skipped silently during combat lockdown; opening mirrors the `/muber` path.
- New module `UI/MinimapButton.lua`; `/reload` is sufficient to install this update.
- Added a static version-sync check so `Muber.toc` and `Core/Constants.lua` can no longer drift apart.

## 0.10.1
- Hide only `CHAT_MSG_SYSTEM` not-found lines that match a recent Muber addon whisper; unrelated player-generated not-found messages remain visible.
- Keep the not-found cooldown handler active regardless of chat-frame filter ordering, using a short exact-message suppression receipt.
- Keep the chat filter read-only because the client may invoke it once per chat frame.
- Added two regression tests covering filter-before-handler and handler-before-filter ordering, plus preservation of unrelated system messages.
- No new addon files were added; `/reload` is sufficient to install this update.

## 0.10.0
- Refactored peer discovery into separate verified contacts, directly heard clients, unverified candidates and actual portal providers.
- Gossip now contains only clients directly heard through valid MUBER addon-message events; WHO, gossip, helper and static seed suggestions are never treated as peers or providers.
- Added persistent whisper retry state, not-found cooldowns and silence-based offline back-off for candidates, direct clients and verified contacts.
- Added separate Muber-owned helper and seed registry formats; both are faction/ruleset/time validated, bounded to 40 entries and remain unverified candidates until they reply. No personal names or privileged seed identities are bundled.
- Added explicit display-name, canonical-key and whisper-address fields throughout discovery records.
- Every Muber client now answers channel discovery pings with H presence; only learned/enabled Mage portals produce D provider beacons.
- Fixed protocol-version bindings that previously resolved as an undefined global.
- Removed visible-chat booking fallbacks and logout-time state reads; all addon protocol messages use the shared paced outbox.
- Added Lua 5.1 compatibility checks, a forbidden-API scan and a multi-client fake-WoW regression harness.
- Fixed forced probes recreating candidates while a not-found cooldown is active.
- Removed offline or silent peers from active contact, direct-client and provider directories while retaining a bounded cooldown record.
- Graceful G departures now clear direct presence and provider listings but retain verified contacts for later rediscovery.
- Added regression coverage for the `/muber peers` slash route, event-sender identity, helper/seed trust boundaries, provider lifecycle, SavedVariables persistence and the 250-byte protocol limit.
- Fixed listen-only recovery so three consecutive hard send failures trigger cooldown even after earlier successful sends; a successful recovery probe clears it.
- New modules were added: a full game restart is required when installing this release.

## 0.9.2
- Normalised local character identity, ignored own channel and whisper echoes, and implemented `/muber peers`.
