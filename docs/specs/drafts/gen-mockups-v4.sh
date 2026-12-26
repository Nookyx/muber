#!/bin/bash
# MUB-134 v4: three axes. Appearance (Default art / Modern flat),
# Theme (palette), Layout (Standard / Sidebar / Cards / Split).
# Palette globals: BG BAR SURF RAISED BORD ACC TXT DIM GOLD
set -e
OUT=/home/nookyx/code/muber/docs/specs/drafts
F=DejaVu-Sans; FB=DejaVu-Sans-Bold
rm -f "$OUT"/MUB-134-*.png

# Palette setters (modern palettes use BAR/SURF/RAISED/BORD/ACC/TXT/DIM)
set_midnight() { BG='#0e1220'; BAR='#161d33'; SURF='#1b2440'; RAISED='#232f52'; BORD='#33406e'; ACC='#7fb8ff'; TXT='#e8ecf5'; DIM='#9aa3b8'; GOLD='#ffd100'; }
set_warm()     { BG='#1a140e'; BAR='#2a2013'; SURF='#332512'; RAISED='#3f2e17'; BORD='#6b5327'; ACC='#ffcf7a'; TXT='#f5ead6'; DIM='#b8a88c'; GOLD='#ffd100'; }
set_light()    { BG='#f2f0eb'; BAR='#ffffff'; SURF='#ffffff'; RAISED='#ffffff'; BORD='#d8d2c4'; ACC='#2f6fde'; TXT='#1e2430'; DIM='#6b7280'; GOLD='#c9a227'; }
# Classic art palettes: BG=rock, BAR=inset, SURF=row, RAISED=panel, BORD=gold border, ACC=accent text, TXT, DIM
set_dark_classic()   { BG='#4a4034'; BAR='#3a332a'; SURF='#2e2820'; RAISED='#3a332a'; BORD='#c8a84b'; ACC='#ffd100'; TXT='#e8e0c8'; DIM='#b8a88c'; GOLD='#ffd100'; }
set_midnight_classic() { BG='#3a3f52'; BAR='#2e3346'; SURF='#2b3044'; RAISED='#2e3346'; BORD='#6f86c8'; ACC='#7fb8ff'; TXT='#e8ecf5'; DIM='#9aa3b8'; GOLD='#ffd100'; }

# ---- Shells (write to $1) ----
shell_modern_top() { # $1 file, $2 active tab x (16,260,504,748,992)
convert -size 1280x720 xc:"$BG" \
  -fill "$BAR" -draw "rectangle 0,0 1279,52" -fill "$BORD" -draw "rectangle 0,52 1279,53" \
  -fill "$ACC" -font $FB -pointsize 18 -annotate +20+34 'Muber' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +120+34 'Portal services' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 1040,12 1200,40" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +1060+30 'Connected 6 drivers' \
  -fill "$ACC" -font $FB -pointsize 16 -annotate +1230+34 'x' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,56 254,90" -draw "rectangle 260,56 498,90" -draw "rectangle 504,56 742,90" -draw "rectangle 748,56 986,90" -draw "rectangle 992,56 1230,90" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+80 'Find a Portal' \
  -fill "$DIM" -font $F -pointsize 14 -annotate +288+80 'My Portals' -annotate +534+80 'Favorites' -annotate +780+80 'Statistics' -annotate +1022+80 'Settings' \
  -fill "$ACC" -draw "rectangle $2,90 $(( $2 + 238 )),92" "$1"
}
shell_modern_sidebar() { # $1 file
convert -size 1280x720 xc:"$BG" \
  -fill "$BAR" -draw "rectangle 0,0 190,719" -fill "$BORD" -draw "rectangle 190,0 191,719" \
  -fill "$ACC" -font $FB -pointsize 20 -annotate +20+36 'Muber' \
  -fill "$RAISED" -draw "rectangle 12,60 178,108" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +28+90 'Find a Portal' \
  -fill "$DIM" -font $F -pointsize 15 -annotate +28+140 'My Portals' -annotate +28+190 'Favorites' -annotate +28+240 'Statistics' -annotate +28+290 'Settings' \
  -fill "$BORD" -draw "rectangle 12,330 178,360" -fill "$DIM" -font $F -pointsize 13 -annotate +28+352 'Connected 6 drivers' "$1"
}
shell_classic_top() { # $1 file
convert -size 1280x720 xc:"$BG" \
  -fill "$BORD" -stroke none -draw "rectangle 2,2 1277,717" \
  -fill "$BAR" -draw "rectangle 14,44 1265,706" \
  -fill "$BORD" -draw "rectangle 14,44 1265,47" -draw "rectangle 14,44 17,706" \
  -fill "$TXT" -font $FB -pointsize 22 -annotate +520+32 'Muber - Mage Uber' \
  -fill "$SURF" -draw "rectangle 28,58 340,92" -draw "rectangle 346,58 658,92" -draw "rectangle 664,58 976,92" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +44+84 'Find a Portal' \
  -fill "$TXT" -font $F -pointsize 15 -annotate +362+84 'My Portals' -annotate +680+84 'Favorites' -annotate +988+84 'Statistics' -annotate +1140+84 'Settings' \
  -fill "$ACC" -draw "rectangle 28,92 340,94" "$1"
}
shell_classic_sidebar() { # $1 file
convert -size 1280x720 xc:"$BG" \
  -fill "$BAR" -draw "rectangle 0,0 190,719" -fill "$BORD" -draw "rectangle 190,0 191,719" \
  -fill "$TXT" -font $FB -pointsize 20 -annotate +20+36 'Muber - Mage Uber' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 12,60 178,108" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +28+90 'Find a Portal' \
  -fill "$TXT" -font $F -pointsize 15 -annotate +28+140 'My Portals' -annotate +28+190 'Favorites' -annotate +28+240 'Statistics' -annotate +28+290 'Settings' \
  -fill "$BORD" -draw "rectangle 12,330 178,360" -fill "$DIM" -font $F -pointsize 13 -annotate +28+352 'Connected 6 drivers' "$1"
}

# ---- Find: Standard table + request card. $1 file, $2 x0, $3 caption ----
# Geometry follows Appendix A.2 (Modern/Standard, window-absolute y):
# status row 106, row 1 at 142 h 40, row 2 at 188 h 24, headers 224,
# divider 232, rows from 238 pitch 36 h 32, request card 492 h 208.
find_standard() {
convert "$1" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+124 'MuberNet Status:' \
  -fill "$ACC" -font $F -pointsize 13 -annotate +$(( $2 + 176 ))+124 'Connected 6 drivers' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 436 )),106 $(( $2 + 546 )),130" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 462 ))+124 'Disconnect' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,142 600,182" \
  -fill "$DIM" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+168 'Search drivers...' \
  -fill "$ACC" -draw "rectangle $(( $2 + 612 )),152 $(( $2 + 652 )),172" -fill '#ffffff' -font $FB -pointsize 12 -annotate +$(( $2 + 626 ))+166 'All' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 658 )),152 $(( $2 + 708 )),172" -draw "rectangle $(( $2 + 714 )),152 $(( $2 + 764 )),172" -draw "rectangle $(( $2 + 770 )),152 $(( $2 + 820 )),172" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 674 ))+166 'SW' -annotate +$(( $2 + 730 ))+166 'IF' -annotate +$(( $2 + 786 ))+166 'Org' \
  -fill "$ACC" -font $FB -pointsize 12 -annotate +$(( $2 + 1040 ))+168 'Scan' \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+206 'Price' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 56 )),188 $(( $2 + 166 )),212" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 72 ))+206 'Any' -annotate +$(( $2 + 182 ))+206 '[ ] Here only' -annotate +$(( $2 + 292 ))+206 '[ ] Fav first' -annotate +$(( $2 + 432 ))+206 'Rating' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 476 )),188 $(( $2 + 566 )),212" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 492 ))+206 'Any' \
  -fill "$BORD" -draw "rectangle $2,232 1264,233" \
  -fill "$ACC" -font $FB -pointsize 12 -annotate +$(( $2 + 16 ))+238 'MAGE' -annotate +$(( $2 + 254 ))+238 'ZONE' -annotate +$(( $2 + 463 ))+238 'PORTALS' -annotate +$(( $2 + 783 ))+238 'NOTE' -annotate +$(( $2 + 1103 ))+238 'RATING' \
  -fill "$RAISED" -draw "rectangle $2,238 1264,270" -draw "rectangle $2,274 1264,306" -draw "rectangle $2,310 1264,342" -draw "rectangle $2,346 1264,378" -draw "rectangle $2,382 1264,414" -draw "rectangle $2,418 1264,450" -draw "rectangle $2,454 1264,480" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 16 ))+264 'Aelindra Moonwhisper' -annotate +$(( $2 + 256 ))+264 'Stormwind City' -annotate +$(( $2 + 785 ))+264 'Always happy to help' \
  -annotate +$(( $2 + 16 ))+300 'Kael Thornblade' -annotate +$(( $2 + 256 ))+300 'Ironforge' -annotate +$(( $2 + 785 ))+300 'Rune of Portals in stock' \
  -annotate +$(( $2 + 16 ))+336 'Lyra Dawnfall' -annotate +$(( $2 + 256 ))+336 'Orgrimmar' -annotate +$(( $2 + 785 ))+336 'Tips welcome' \
  -annotate +$(( $2 + 16 ))+372 'Thistle Dawnbreeze' -annotate +$(( $2 + 256 ))+372 'Darnassus' -annotate +$(( $2 + 785 ))+372 'Online since login' \
  -fill "$ACC" -draw "rectangle $(( $2 + 463 )),246 $(( $2 + 483 )),266" -draw "rectangle $(( $2 + 525 )),246 $(( $2 + 545 )),266" -draw "rectangle $(( $2 + 463 )),282 $(( $2 + 483 )),302" -draw "rectangle $(( $2 + 463 )),318 $(( $2 + 483 )),338" -draw "rectangle $(( $2 + 463 )),354 $(( $2 + 483 )),374" \
  -fill "$GOLD" -font $F -pointsize 13 -annotate +$(( $2 + 491 ))+264 '1g' -annotate +$(( $2 + 491 ))+300 'FREE' -annotate +$(( $2 + 491 ))+336 '2g' -annotate +$(( $2 + 491 ))+372 '1g' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,492 1264,700" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +$(( $2 + 16 ))+520 'Request - Aelindra Moonwhisper' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 16 ))+554 '[ ] Stormwind City - 1g' -annotate +$(( $2 + 16 ))+584 '[ ] Ironforge - FREE' -annotate +$(( $2 + 16 ))+614 '[ ] Darnassus - 1g' -annotate +$(( $2 + 683 ))+554 '[ ] Food' -annotate +$(( $2 + 683 ))+584 '[ ] Water' \
  -fill "$ACC" -draw "rectangle $(( $2 + 16 )),634 $(( $2 + 204 )),674" -fill '#ffffff' -font $FB -pointsize 14 -annotate +$(( $2 + 62 ))+658 'Request Portal' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +$2+712 "$3" "$1"
}
# ---- Find: Cards grid + request card. $1 file, $2 x0, $3 caption ----
# Status row 106, row 1 at 142 h 40, row 2 at 188 h 24, grid viewport
# 218-480, card 388x144 pitch 404x160 (section 6.5); request card
# fixed at y 492 h 208.
find_cards() {
convert "$1" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+124 'MuberNet Status:' \
  -fill "$ACC" -font $F -pointsize 13 -annotate +$(( $2 + 176 ))+124 'Connected 6 drivers' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 436 )),106 $(( $2 + 546 )),130" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 462 ))+124 'Disconnect' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,142 600,182" \
  -fill "$DIM" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+168 'Search drivers...' \
  -fill "$ACC" -draw "rectangle $(( $2 + 612 )),152 $(( $2 + 652 )),172" -fill '#ffffff' -font $FB -pointsize 12 -annotate +$(( $2 + 626 ))+166 'All' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 658 )),152 $(( $2 + 708 )),172" -draw "rectangle $(( $2 + 714 )),152 $(( $2 + 764 )),172" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 674 ))+166 'SW' -annotate +$(( $2 + 730 ))+166 'IF' \
  -fill "$ACC" -font $FB -pointsize 12 -annotate +$(( $2 + 1040 ))+168 'Scan' \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+206 'Price' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 56 )),188 $(( $2 + 166 )),212" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 72 ))+206 'Any' -annotate +$(( $2 + 182 ))+206 '[ ] Here only' -annotate +$(( $2 + 292 ))+206 '[ ] Fav first' -annotate +$(( $2 + 432 ))+206 'Rating' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 476 )),188 $(( $2 + 566 )),212" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 492 ))+206 'Any' \
  -fill "$SURF" -stroke "$ACC" -draw "rectangle $2,218 $(( $2 + 388 )),362" \
  -fill "$RAISED" -draw "rectangle $(( $2 + 12 )),230 $(( $2 + 44 )),262" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +$(( $2 + 64 ))+256 'Aelindra Moonwhisper' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 64 ))+280 'Stormwind City' -annotate +$(( $2 + 64 ))+300 'Always happy to help' \
  -fill "$ACC" -draw "rectangle $(( $2 + 12 )),314 $(( $2 + 32 )),334" -draw "rectangle $(( $2 + 40 )),314 $(( $2 + 60 )),334" \
  -fill "$GOLD" -font $F -pointsize 12 -annotate +$(( $2 + 72 ))+330 '1g' -annotate +$(( $2 + 100 ))+330 'FREE' \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 300 ))+330 '[star] 4.5' -annotate +$(( $2 + 344 ))+330 '[Fav]' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 404 )),218 $(( $2 + 792 )),362" \
  -fill "$RAISED" -draw "rectangle $(( $2 + 416 )),230 $(( $2 + 448 )),262" \
  -fill "$TXT" -font $FB -pointsize 15 -annotate +$(( $2 + 468 ))+256 'Kael Thornblade' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 468 ))+280 'Ironforge' -annotate +$(( $2 + 468 ))+300 'Rune of Portals in stock' \
  -fill "$ACC" -draw "rectangle $(( $2 + 416 )),314 $(( $2 + 436 )),334" \
  -fill "$GOLD" -font $F -pointsize 12 -annotate +$(( $2 + 448 ))+330 'FREE' \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 704 ))+330 '[star] 4.0' -annotate +$(( $2 + 748 ))+330 '[Fav]' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,378 $(( $2 + 388 )),522" \
  -fill "$RAISED" -draw "rectangle $(( $2 + 12 )),390 $(( $2 + 44 )),422" \
  -fill "$TXT" -font $FB -pointsize 15 -annotate +$(( $2 + 64 ))+416 'Lyra Dawnfall' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 64 ))+440 'Orgrimmar' -annotate +$(( $2 + 64 ))+460 'Tips welcome' \
  -fill "$ACC" -draw "rectangle $(( $2 + 12 )),474 $(( $2 + 32 )),494" \
  -fill "$GOLD" -font $F -pointsize 12 -annotate +$(( $2 + 72 ))+490 '2g' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,492 1264,700" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +$(( $2 + 16 ))+520 'Request - Aelindra Moonwhisper' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 16 ))+554 '[ ] Stormwind City - 1g' -annotate +$(( $2 + 16 ))+584 '[ ] Ironforge - FREE' -annotate +$(( $2 + 683 ))+554 '[ ] Food' -annotate +$(( $2 + 683 ))+584 '[ ] Water' \
  -fill "$ACC" -draw "rectangle $(( $2 + 16 )),634 $(( $2 + 204 )),674" -fill '#ffffff' -font $FB -pointsize 14 -annotate +$(( $2 + 62 ))+658 'Request Portal' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +$2+712 "$3" "$1"
}
# ---- Find: Split master-detail. $1 file, $2 x0, $3 caption ----
# Status row 106, search 142 h 40 over the left column, full-width
# filter row at 188 h 24, panes 222-700, master rows pitch 56 h 48
# (section 6.6).
find_split() {
convert "$1" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+124 'MuberNet Status:' \
  -fill "$ACC" -font $F -pointsize 13 -annotate +$(( $2 + 176 ))+124 'Connected 6 drivers' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 436 )),106 $(( $2 + 546 )),130" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 462 ))+124 'Disconnect' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,142 $(( $2 + 444 )),182" \
  -fill "$DIM" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+168 'Search drivers...' \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+206 'Price' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 56 )),188 $(( $2 + 166 )),212" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 72 ))+206 'Any' -annotate +$(( $2 + 182 ))+206 '[ ] Here only' -annotate +$(( $2 + 292 ))+206 '[ ] Fav first' -annotate +$(( $2 + 432 ))+206 'Rating' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 476 )),188 $(( $2 + 566 )),212" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 492 ))+206 'Any' \
  -fill "$RAISED" -draw "rectangle $2,222 $(( $2 + 444 )),270" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +$(( $2 + 16 ))+250 'Aelindra Moonwhisper' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+270 'Stormwind City - 1g' \
  -fill "$SURF" -draw "rectangle $2,278 $(( $2 + 444 )),326" -draw "rectangle $2,334 $(( $2 + 444 )),382" -draw "rectangle $2,390 $(( $2 + 444 )),438" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 16 ))+306 'Kael Thornblade' -annotate +$(( $2 + 16 ))+362 'Lyra Dawnfall' -annotate +$(( $2 + 16 ))+418 'Thistle Dawnbreeze' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+326 'Ironforge - FREE' -annotate +$(( $2 + 16 ))+382 'Orgrimmar - 2g' -annotate +$(( $2 + 16 ))+438 'Darnassus - 1g' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 460 )),222 1264,700" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +$(( $2 + 476 ))+250 'Aelindra Moonwhisper' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 476 ))+274 'Stormwind City' -annotate +$(( $2 + 476 ))+294 'Always happy to help' -annotate +$(( $2 + 476 ))+314 '[star] 4.5' \
  -fill "$BORD" -draw "rectangle $(( $2 + 476 )),332 $(( $2 + 1248 )),333" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +$(( $2 + 476 ))+360 'Request a portal' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 476 ))+394 '[ ] Stormwind City - 1g' -annotate +$(( $2 + 476 ))+424 '[ ] Ironforge - FREE' -annotate +$(( $2 + 476 ))+454 '[ ] Darnassus - 1g' -annotate +$(( $2 + 920 ))+394 '[ ] Food' -annotate +$(( $2 + 920 ))+424 '[ ] Water' \
  -fill "$ACC" -draw "rectangle $(( $2 + 476 )),660 $(( $2 + 664 )),700" -fill '#ffffff' -font $FB -pointsize 14 -annotate +$(( $2 + 522 ))+684 'Request Portal' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +$2+712 "$3" "$1"
}
# ---- Favorites: Standard / Cards / Split. $1 file, $2 x0, $3 mode, $4 caption ----
favorites() {
convert "$1" \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,106 $(( $2 + 284 )),146" \
  -fill "$DIM" -font $F -pointsize 13 -annotate +$(( $2 + 16 ))+132 'Search favorites...' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 308 ))+132 '[ ] Online only' -annotate +$(( $2 + 498 ))+132 '[ ] Offering only' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 730 )),106 $(( $2 + 850 )),146" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 746 ))+132 'Rating: Any' "$1"
if [ "$3" = standard ]; then
convert "$1" \
  -fill "$BORD" -draw "rectangle $2,176 1264,177" \
  -fill "$ACC" -font $FB -pointsize 12 -annotate +$(( $2 + 16 ))+166 'MAGE / ZONE' -annotate +$(( $2 + 314 ))+166 'RATING / STATUS' -annotate +$(( $2 + 624 ))+166 'NOTE' -annotate +$(( $2 + 1164 ))+166 'REMOVE' \
  -fill "$RAISED" -draw "rectangle $2,182 1264,230" -draw "rectangle $2,234 1264,282" -draw "rectangle $2,286 1264,334" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 16 ))+208 'Aelindra Moonwhisper' -annotate +$(( $2 + 16 ))+268 'Kael Thornblade' -annotate +$(( $2 + 16 ))+328 'Lyra Dawnfall' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+228 'Stormwind City' -annotate +$(( $2 + 16 ))+288 'Ironforge' -annotate +$(( $2 + 16 ))+348 'Orgrimmar' \
  -fill "$ACC" -font $F -pointsize 13 -annotate +$(( $2 + 314 ))+208 '***** Offering' -annotate +$(( $2 + 314 ))+268 '**** Offering' -annotate +$(( $2 + 314 ))+328 '*** Not Offering' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 624 ))+208 '[ Always happy to help ]' -annotate +$(( $2 + 624 ))+268 '[ Rune of Portals in stock ]' -annotate +$(( $2 + 624 ))+328 '[ Tips welcome ]' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 1154 )),192 $(( $2 + 1232 )),220" -draw "rectangle $(( $2 + 1154 )),244 $(( $2 + 1232 )),272" -draw "rectangle $(( $2 + 1154 )),296 $(( $2 + 1232 )),324" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 1184 ))+210 'Remove' -annotate +$(( $2 + 1184 ))+262 'Remove' -annotate +$(( $2 + 1184 ))+314 'Remove' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +$2+712 "$4" "$1"
elif [ "$3" = cards ]; then
convert "$1" \
  -fill "$SURF" -stroke "$ACC" -draw "rectangle $2,162 $(( $2 + 388 )),306" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +$(( $2 + 28 ))+190 'Aelindra Moonwhisper' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 12 ))+214 'Stormwind City' -annotate +$(( $2 + 12 ))+234 '[star] 4.5 Offering' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 12 ))+264 '[ Always happy to help ]' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 12 )),284 $(( $2 + 132 )),312" -draw "rectangle $(( $2 + 256 )),284 $(( $2 + 376 )),312" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 44 ))+302 'Whisper' -annotate +$(( $2 + 284 ))+302 'Remove' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 404 )),162 $(( $2 + 792 )),306" \
  -fill "$TXT" -font $FB -pointsize 15 -annotate +$(( $2 + 432 ))+190 'Kael Thornblade' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 416 ))+214 'Ironforge' -annotate +$(( $2 + 416 ))+234 '[star] 4.0 Offering' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 416 ))+264 '[ Rune of Portals in stock ]' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 416 )),284 $(( $2 + 536 )),312" -draw "rectangle $(( $2 + 660 )),284 $(( $2 + 780 )),312" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 448 ))+302 'Whisper' -annotate +$(( $2 + 688 ))+302 'Remove' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $2,322 $(( $2 + 388 )),466" \
  -fill "$TXT" -font $FB -pointsize 15 -annotate +$(( $2 + 28 ))+350 'Lyra Dawnfall' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 12 ))+374 'Orgrimmar' -annotate +$(( $2 + 12 ))+394 '[star] 3.0 Not Offering' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 12 ))+424 '[ Tips welcome ]' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 12 )),444 $(( $2 + 132 )),472" -draw "rectangle $(( $2 + 256 )),444 $(( $2 + 376 )),472" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +$(( $2 + 44 ))+462 'Whisper' -annotate +$(( $2 + 284 ))+462 'Remove' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +$2+712 "$4" "$1"
else # split
convert "$1" \
  -fill "$RAISED" -draw "rectangle $2,222 $(( $2 + 444 )),270" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +$(( $2 + 16 ))+250 'Aelindra Moonwhisper' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+270 'Stormwind City - [star] 4.5' \
  -fill "$SURF" -draw "rectangle $2,278 $(( $2 + 444 )),326" -draw "rectangle $2,334 $(( $2 + 444 )),382" -draw "rectangle $2,390 $(( $2 + 444 )),438" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +$(( $2 + 16 ))+306 'Kael Thornblade' -annotate +$(( $2 + 16 ))+362 'Lyra Dawnfall' -annotate +$(( $2 + 16 ))+418 'Thistle Dawnbreeze' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 16 ))+326 'Ironforge - [star] 4.0' -annotate +$(( $2 + 16 ))+382 'Orgrimmar - [star] 3.0' -annotate +$(( $2 + 16 ))+438 'Darnassus - No rating' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 460 )),222 1264,700" \
  -fill "$ACC" -font $FB -pointsize 15 -annotate +$(( $2 + 476 ))+250 'Aelindra Moonwhisper' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +$(( $2 + 476 ))+274 'Stormwind City - Online - Offering' -annotate +$(( $2 + 476 ))+294 '[star] 4.5' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 476 ))+334 'Note: [ Always happy to help ]' \
  -fill "$ACC" -draw "rectangle $(( $2 + 476 )),380 $(( $2 + 596 )),408" -fill '#ffffff' -font $FB -pointsize 13 -annotate +$(( $2 + 512 ))+400 'Whisper' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle $(( $2 + 616 )),380 $(( $2 + 736 )),408" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +$(( $2 + 652 ))+400 'Remove' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +$2+712 "$4" "$1"
fi
}
# ---- Modern Standard other tabs (Midnight, top shell) ----
portals_standard() {
convert "$1" \
  -fill "$TXT" -font $FB -pointsize 15 -annotate +16+128 'Portal Service: OFFERING' \
  -fill "$ACC" -draw "rectangle 16,138 180,172" -fill '#ffffff' -font $FB -pointsize 13 -annotate +48+158 'Stop offering' \
  -fill "$DIM" -font $F -pointsize 13 -annotate +1080+128 'Rune of Portals: 12' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,188 1264,272" \
  -fill "$ACC" -font $FB -pointsize 13 -annotate +32+216 'REQUESTS (2)' \
  -fill "$RAISED" -draw "rectangle 32,230 1248,258" -draw "rectangle 32,262 1248,290" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +48+248 'Aelindra Moonwhisper wants Stormwind City - 1g' -annotate +48+280 'Kael Thornblade wants Ironforge - FREE' \
  -fill "$ACC" -draw "rectangle 1050,232 1140,256" -fill '#ffffff' -font $FB -pointsize 12 -annotate +1072+250 'Accept' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 1152,232 1240,256" -draw "rectangle 1050,264 1140,288" -draw "rectangle 1152,264 1240,288" \
  -fill "$TXT" -font $F -pointsize 12 -annotate +1174+250 'Decline' -annotate +1072+282 'Accept' -annotate +1174+282 'Decline' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,290 800,620" \
  -fill "$ACC" -font $FB -pointsize 13 -annotate +32+318 'PORTAL' -annotate +262+318 'OFFER' -annotate +306+318 'PRICE' \
  -fill "$RAISED" -draw "rectangle 32,332 784,368" -draw "rectangle 32,372 784,408" -draw "rectangle 32,412 784,448" -draw "rectangle 32,452 784,488" -draw "rectangle 32,492 784,528" \
  -fill "$ACC" -draw "rectangle 40,340 60,360" -draw "rectangle 40,380 60,400" -draw "rectangle 40,420 60,440" -draw "rectangle 40,460 60,480" -draw "rectangle 40,500 60,520" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +70+358 'Stormwind City' -annotate +70+398 'Ironforge' -annotate +70+438 'Darnassus' -annotate +70+478 'Orgrimmar' -annotate +70+518 'Thunder Bluff' \
  -annotate +262+358 '[x]' -annotate +262+398 '[x]' -annotate +262+438 '[ ]' -annotate +262+478 '[x]' -annotate +262+518 '[ ]' \
  -fill "$GOLD" -font $F -pointsize 13 -annotate +306+358 '1g' -annotate +306+398 'FREE' -annotate +306+438 '2g' -annotate +306+478 '1g' -annotate +306+518 '1g' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 816,290 1264,620" \
  -fill "$ACC" -font $FB -pointsize 13 -annotate +832+318 'MUBER EATS' \
  -fill "$RAISED" -draw "rectangle 832,340 1248,396" -draw "rectangle 832,406 1248,462" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +848+368 'Food' -annotate +848+434 'Water' -annotate +832+368 '[x]' -annotate +832+434 '[ ]' \
  -fill "$GOLD" -font $F -pointsize 13 -annotate +920+368 '1g' -annotate +920+434 '1g' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +832+520 'Driver note: [ Always happy to help ]' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +16+712 'MODERN + Midnight + Standard: My Portals. Requests card first (as today), then offer cards.' "$1"
}
stats_standard() {
convert "$1" \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,102 640,470" -draw "rectangle 656,102 1264,470" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+130 'AS A DRIVER' -annotate +672+130 'AS A RIDER' \
  -fill "$BORD" -draw "rectangle 32,146 624,147" -draw "rectangle 672,146 1248,147" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +32+174 'Portals offered' -annotate +32+202 'Gold earned' -annotate +32+230 'Reviews received' -annotate +32+258 'Muber Eats served' -annotate +32+286 'Stormwind City' -annotate +32+314 'Ironforge' \
  -fill "$GOLD" -font $F -pointsize 14 -annotate +560+174 '42' -annotate +560+202 '18g' -annotate +560+230 '4.6' -annotate +560+258 '7' -annotate +560+286 '18' -annotate +560+314 '12' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +672+174 'Requests sent' -annotate +672+202 'Accepted' -annotate +672+230 'Gold spent' -annotate +672+258 'Muber Eats requested' -annotate +672+286 'Darnassus' -annotate +672+314 'Orgrimmar' \
  -fill "$GOLD" -font $F -pointsize 14 -annotate +1200+174 '9' -annotate +1200+202 '8' -annotate +1200+230 '6g' -annotate +1200+258 '2' -annotate +1200+286 '3' -annotate +1200+314 '2' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,490 1264,700" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+518 'RIDE HISTORY' \
  -fill "$BORD" -draw "rectangle 32,534 1248,535" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +32+562 'Stormwind City - Aelindra Moonwhisper - 1g' -annotate +32+590 'Ironforge - Kael Thornblade - FREE' -annotate +32+618 'Darnassus - Thistle Dawnbreeze - 1g' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +16+712 'MODERN + Midnight + Standard: Statistics. Two cards plus ride-history card.' "$1"
}
settings_standard() {
convert "$1" \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,102 1264,212" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+130 'NETWORK' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +32+162 'MuberNet: Connected' -annotate +32+188 'Channel: MuberNet joined' -annotate +32+214 'Peers: 6 drivers discovered' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,226 1264,382" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+254 'BEHAVIOR' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +32+288 '[x] Play a sound whenever there is a new request' -annotate +32+318 '[x] Automatically join MuberNet on login' -annotate +32+348 '[x] Show Minimap Button' \
  -fill "$SURF" -stroke "$ACC" -draw "rectangle 16,396 1264,530" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+424 'APPEARANCE' \
  -fill "$TXT" -font $F -pointsize 14 -annotate +32+462 'Appearance' -annotate +32+498 'Theme' -annotate +32+534 'Layout' \
  -fill "$RAISED" -stroke "$BORD" -draw "rectangle 180,450 380,486" -draw "rectangle 180,486 380,522" -draw "rectangle 180,522 380,558" \
  -fill "$TXT" -font $F -pointsize 14 -annotate +196+470 'Modern' -annotate +196+506 'Midnight' -annotate +196+542 'Standard' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +400+470 'Art language. Default or Modern.' -annotate +400+506 'Palette. Dark, Midnight, Warm Tavern, Light, High Contrast.' -annotate +400+542 'Arrangement. Standard, Sidebar, Cards, Split.' \
  -fill "$SURF" -stroke "$BORD" -draw "rectangle 16,544 1264,700" \
  -fill "$ACC" -font $FB -pointsize 14 -annotate +32+572 'DIAGNOSTICS' \
  -fill "$RAISED" -stroke "$BORD" -draw "rectangle 32,592 170,626" -draw "rectangle 182,592 270,626" \
  -fill "$TXT" -font $F -pointsize 13 -annotate +52+612 'Network Test' -annotate +200+612 'Help' \
  -fill "$DIM" -font $F -pointsize 12 -annotate +32+650 'Muber network presence is separate from portal advertising...' \
  -fill "$TXT" -font $F -pointsize 13 -annotate +32+682 'Installed version: 0.18.0-beta.10' \
  -font $F -pointsize 12 -fill "$DIM" -annotate +16+712 'MODERN + Midnight + Standard: Settings. Three dropdowns: Appearance, Theme, Layout.' "$1"
}

# ---- Generate the set ----
set_dark_classic; shell_classic_top /tmp/m1.png; find_standard /tmp/m1.png 28 'Default appearance + Dark + Standard: Find, current look.'; mv /tmp/m1.png "$OUT/MUB-134-default-dark-standard-find.png"
set_midnight; shell_modern_top /tmp/m2.png 16; find_standard /tmp/m2.png 16 'MODERN + Midnight + Standard: Find. Flat shell, same controls.'; mv /tmp/m2.png "$OUT/MUB-134-modern-midnight-standard-find.png"
set_midnight; shell_modern_sidebar /tmp/m3.png; find_standard /tmp/m3.png 210 'MODERN + Midnight + Sidebar: Find. Nav rail, table list unchanged.'; mv /tmp/m3.png "$OUT/MUB-134-modern-midnight-sidebar-find.png"
set_warm; shell_modern_top /tmp/m4.png 16; find_split /tmp/m4.png 16 'MODERN + Warm Tavern + Split: Find. Detail pane always visible.'; mv /tmp/m4.png "$OUT/MUB-134-modern-warmtavern-split-find.png"
set_midnight; shell_modern_top /tmp/m5.png 16; find_cards /tmp/m5.png 16 'MODERN + Midnight + Cards: Find. Card grid, request card below.'; mv /tmp/m5.png "$OUT/MUB-134-modern-midnight-cards-find.png"
set_midnight_classic; shell_classic_sidebar /tmp/m6.png; find_standard /tmp/m6.png 210 'Default appearance + Midnight + Sidebar: layout works with classic art too.'; mv /tmp/m6.png "$OUT/MUB-134-default-midnight-sidebar-find.png"
set_dark_classic; shell_classic_top /tmp/m7.png; find_cards /tmp/m7.png 28 'Default appearance + Dark + Cards: card grid with rock/marble skin.'; mv /tmp/m7.png "$OUT/MUB-134-default-dark-cards-find.png"
set_midnight; shell_modern_top /tmp/m8.png 504; favorites /tmp/m8.png 16 standard 'MODERN + Midnight + Standard: Favorites. Raised rows, note edits, Remove.'; mv /tmp/m8.png "$OUT/MUB-134-modern-midnight-standard-favorites.png"
set_midnight; shell_modern_top /tmp/m9.png 504; favorites /tmp/m9.png 16 cards 'MODERN + Midnight + Cards: Favorites. Whisper and Remove on every card.'; mv /tmp/m9.png "$OUT/MUB-134-modern-midnight-cards-favorites.png"
set_warm; shell_modern_top /tmp/m10.png 504; favorites /tmp/m10.png 16 split 'MODERN + Warm Tavern + Split: Favorites. Note edit and Remove in the detail pane.'; mv /tmp/m10.png "$OUT/MUB-134-modern-warmtavern-split-favorites.png"
set_midnight; shell_modern_top /tmp/m11.png 260; portals_standard /tmp/m11.png; mv /tmp/m11.png "$OUT/MUB-134-modern-midnight-standard-portals.png"
set_midnight; shell_modern_top /tmp/m12.png 748; stats_standard /tmp/m12.png; mv /tmp/m12.png "$OUT/MUB-134-modern-midnight-standard-stats.png"
set_midnight; shell_modern_top /tmp/m13.png 992; settings_standard /tmp/m13.png; mv /tmp/m13.png "$OUT/MUB-134-modern-midnight-standard-settings.png"
set_light; shell_modern_top /tmp/m14.png 16; find_standard /tmp/m14.png 16 'MODERN + Light + Standard: Find. Light is a palette, not a layout.'; mv /tmp/m14.png "$OUT/MUB-134-modern-light-standard-find.png"
identify -format "%f %wx%h\n" "$OUT"/MUB-134-*.png
