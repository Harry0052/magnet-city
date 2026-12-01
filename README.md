# Magnet City

**[Play it in your browser](https://harry0052.github.io/magnet-city/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original arcade game for phones, built with **Godot 4.7** and GDScript.

A horseshoe magnet rolls up the street of a bright toy city. Drag left and
right to steer it. Anything metal within its pull slides in and sticks, and
the magnet grows: paperclips and screws first, then cans and wrenches, then
bikes and carts by the kerb, until it yanks whole road signs, lamp posts and
toy cars across the street, and in the end the town bell and a ship's
anchor.

Each district is a 90-second run with a target mass. The heavier the magnet,
the wider it pulls and the higher its tier. Something too heavy for your tier
wobbles where it stands and shows the tier it needs. Reach the target for a
star, and more mass for more. Pull five things of the same metal in a row for
a sorting bonus, and quick pickups build a combo. A retry is the very same
street.

Four districts (Toy Suburbs, Market Street, Downtown, Harbor) open one after
another. Stars open five magnet skins, and everything you ever pull in builds
seven scrap sculptures in the museum, even on runs that miss the target.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases or links.

| Magnet City | Steer to pull in metal | Grow bigger, pull bigger | Yank the town bell | Three stars | Four districts | Scrap sculptures | The harbor anchor |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_magnet_city.png) | ![](store/screenshots/02_steer_to_pull_in_metal.png) | ![](store/screenshots/03_grow_bigger_pull_bigger.png) | ![](store/screenshots/04_yank_the_town_bell.png) | ![](store/screenshots/05_three_stars.png) | ![](store/screenshots/06_four_districts.png) | ![](store/screenshots/07_scrap_sculptures.png) | ![](store/screenshots/08_the_harbor_anchor.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - every pickup is counted once, and a result is never recorded twice (T01);
    - pulling uses plain data drawn by one canvas: no physics bodies, a fixed node count, at most 30 things in flight (T02);
    - something too heavy doesn't move an inch until the magnet reaches its tier (T03);
    - the clock waits for the first touch and freezes on pause (T04);
    - every district's target is reached by two steering pilots, but not without steering (T05);
    - the same street and steering replay exactly (T06);
    - tiers and pull radius, combos and sorting, stars, districts, skins, sculptures, save repair, random steering.
  - A content report that plays every district by the game's rules.
  - An automated play-through with real finger steering, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - the first run, waiting for a touch, then steering;
    - the app sent to the background;
    - pause;
    - the result card;
    - the next district, the districts and a new magnet;
    - the museum and the settings.

    On every screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real people on a physical phone.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Steer.** Drag left and right anywhere on the street; the magnet heads for your finger. The clock starts on your first touch.
- **Pull.** Anything metal inside the dashed ring slides in, if your tier is high enough:
  - tier 1: paperclips, screws, nails, bottle caps;
  - tier 2 (mass 25): cans, spoons, padlocks, wrenches;
  - tier 3 (mass 120): bikes, trolleys, scooters, hydrants;
  - tier 4 (mass 400): road signs, mailboxes, lamp posts, toy cars, and the landmarks.

  Too heavy? It wobbles and shows a badge with the tier it needs.
- **Score.**
  - Mass counts toward the target: one star at the target, two at 1.3 times it, three at 1.6 times.
  - Points also come from combos (quick pickups) and sorting (five of the same metal in a row: steel, tin or brass).
- **Progress.**
  - Reaching a district's target opens the next.
  - Stars open magnets.
  - All the scrap you collect builds the museum's sculptures.
- **Pause** stops the clock; restarting mid-run asks first. A retry is the same street.
- **Settings:**
  - music and sound volumes;
  - vibration;
  - reduce motion (no wobble, spin or pulse);
  - larger text;
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/magnet-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, the districts, a run, the museum
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the street layout (seeded), the run (magnet, pull, tiers, score), a steering pilot, progress
scripts/ui/             screens and the drawings (the street, every metal thing, the magnet, sculptures)
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   city.json (items, districts, skins, sculptures, tuning)
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (district report, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/` holds every rule with no nodes, run in fixed 1/60-second
steps. The screen only draws it and feeds it the steering, so the tests,
content report and bots use exactly the rules a player meets.

## Making districts

- Districts are a seed, a target and a mix of items by how far along the street they appear, in `data/city.json`.
- After a change, play every district again:

```bash
godot --headless --path . --script res://tools/district_report.gd
```

- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, districts, code, art and audio in this repository are original
to this project. See [LICENSE.md](LICENSE.md) for terms and third-party
notices: the Godot Engine, and the Nunito and Fredoka fonts under the SIL
Open Font License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
