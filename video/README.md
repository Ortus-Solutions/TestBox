# TestBox videos

Scripts that build the TestBox trailers. This folder is not part of the published package (it is in the `ignore` list of `box.json`), and everything the scripts generate goes to `video/out/`, which git ignores.

## BoxLang Code Coverage trailer

About 76 seconds, 1280x720, BoxLang only. The voice is Kokoro `heart` through [bx-audio](https://forgebox.io/view/bx-audio), the picture is filmed with [bx-playwright](https://forgebox.io/view/bx-playwright), and the music is the bx-audio `house.bxs` example (124 bpm) cut to the length of the picture. Without `out/music.wav` the render falls back to a built-in slow cue.

| # | Scene | What you see | Narration |
| - | ----- | ------------ | --------- |
| 1 | Opening | Title card | Introducing code coverage in TestBox. |
| 2 | Run | The command, with the profiler switch called out | Powered by the BoxLang code profiler. No agents, no instrumentation, no license to buy. |
| 3 | CLI | Real `./run --coverage` output landing on the total | Run your suite as usual. TestBox counts every line your tests execute, and prints the total. |
| 4 | Card | The coverage card in the HTML report, details, dark theme | Your HTML report gets a coverage card, with your best and worst covered files one click away. |
| 5 | Browser | Filter, fold, open a file, jump to missed lines | Open the coverage browser. Filter by level, fold by folder, and see exactly which lines ran, and how often. Press N to jump to the next missed line. |
| 6 | Exports | Cobertura, LCOV and SonarQube files from a real run | Export Cobertura, LCOV and SonarQube reports for any tool you already use. |
| 7 | CI | Real GitHub captures: the coverage comment and the run artifacts | In CI, publish a coverage comment on every pull request, and keep the full report as an artifact. |
| 8 | Closing | testbox.run and boxlang.io | BoxLang Code Coverage. Know what your tests cover. |

The text, voice and minimum scene lengths live in `scenes.json`. Scene lengths grow to fit the spoken line, so picture and voice always stay in sync.

## Requirements

- BoxLang 1.17 or newer with the profiler switch on for the capture step: `BOXLANG_CODEPROFILERENABLED=true`
- Modules: `install-bx-module bx-audio bx-playwright`
- A Chromium for bx-playwright (`bxplaywright install chromium`)
- `ffmpeg` on the PATH (or `bx-audio ffmpeg install`)
- The framework dependencies in `system/modules` (`box install`)
- The first narration run downloads the Kokoro engine and voice into `~/.bxaudio`

## Build it

Run from the `video/` folder.

```bash
# 1. The real data the scenes film: results page, coverage browser, Cobertura, LCOV and SonarQube files
BOXLANG_CODEPROFILERENABLED=true boxlang capture/suite.bxs

# 2. Real captures of the coverage comment and the CI run on GitHub
boxlang capture/github.bxs

# 3. The voice-over, one clip per scene, and out/timings.json
boxlang narrate.bxs

# 4. Film every scene (use --only=05-browser to redo one)
boxlang record.bxs

# 5. Cut, score, master and mux
boxlang render.bxs
```

The result is `out/BoxLang-Code-Coverage-Trailer.mp4`, plus `out/BoxLang-Code-Coverage-Trailer.srt` with captions.

## Files

| File | Purpose |
| ---- | ------- |
| `scenes.json` | Title, voice, speed and the narration and minimum length of each scene |
| `capture/suite.bxs` | Runs the TestBox suite with coverage and writes every report the trailer films |
| `capture/github.bxs` | Screenshots the real pull request comment and CI run with bx-playwright |
| `narrate.bxs` | Speaks each line with Kokoro and writes the timings |
| `record.bxs` | Films each scene with bx-playwright, scripted to the timings |
| `render.bxs` | Cuts the scenes, builds the music, ducks it under the voice, masters and muxes |
| `scenes/` | The title cards, terminal replay, exports panel and CI scene pages |

## Pronunciation

Each scene has `text` (captions and on-screen wording) and an optional `say` (what Kokoro speaks). Use `say` to respell words the voice gets wrong, for example `Box Lang`, `Code Pro-filer` and `Git Lab`.

## Music

```bash
cd out
boxlang ~/.boxlang/modules/bx-audio/examples/03-house/house.bxs --bars=40 --out=$PWD/music.wav
```

`render.bxs` picks up `out/music.wav` automatically, or pass `--music=<file>`.
