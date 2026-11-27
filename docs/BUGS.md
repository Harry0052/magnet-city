# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a person on a phone. | The blueprint's top risks are steering feel, readability of small items at speed, and targets that are too easy or too hard. Targets were set between what no steering gets and what two steering pilots get (`docs/district_report.txt`). But the pilots react instantly; people won't. | Run `docs/MANUAL_TEST.md`; adjust `target` in `data/city.json` if needed (the report re-checks). |
| 2 | Small items are drawn 1.7 times their pickup size. | So a screw reads on a phone; the pull ring shows the real reach. Players may feel they "touched" something the magnet didn't take. | Watch the manual test. |
| 3 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.magnetcity`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | Something still flying in when the clock hits zero isn't counted. | It's never more than a few small things; the result shows the mass that arrived. |
| 7 | The play-through steers with a real finger for the first part of the run, then lets the built-in pilot finish the 90 seconds faster than real time. | The same rules run either way; the soak plays whole runs by random touch in real time. |
| 8 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 9 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 10 | English only. | All text is in `data/city.json` or the screen scripts. |
