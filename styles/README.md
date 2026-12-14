# styles

Starting points for `reel.json` (the one config file `reel-editor` renders from). Copy one into
`projects/<name>/reel.json`, fix `source`, `edl` and `out`, then run
`.claude/skills/reel-editor/scripts/reel.py render projects/<name>/reel.json`. Paths inside a
`reel.json` are relative to that file. The files here are plain JSON, so the reasoning lives in this README.

| Preset | For | Why it is set up this way |
| --- | --- | --- |
| `boxing-talk.json` | Coach or fighter talking to camera: technique tips, fight-week updates, post-fight thoughts | Cuts come from the transcript (`plan`), the frame follows the face, captions are plain "native" text. `audio.chain` is `none`: one static gain to -14 LUFS, nothing that changes the voice. |
| `boxing-action.json` | Sparring, pad work, bag work, fight footage | No speech-driven cutting: the `edl` is written by hand from the footage. `reframe` is `center` because with two fighters the face tracker jumps to whoever is closer to the lens. `punch_in` is 1.0 so no digital zoom is added to fast movement. Captions are off; one hook line at the top. |

## Rules for authentic boxing footage

- **Keep the gym.** Use `"audio": {"chain": "none"}` (or `"light"`). The `radio` chain has an expander
  and a de-esser that swallow bag impacts, glove snaps and corner shouts; `denoise` does the same.
- **Wide ring shots:** `"reframe": "fit"` shows the whole 16:9 frame over a blurred fill instead of
  cropping a fighter out. `"center"` crops the middle; `"face"` is for a single speaker only.
- **No invented text.** A hook card or caption states what was said or what the user gave as a fact:
  no made-up records, results or quotes.
- **Music:** only tracks with a licence that covers Instagram. Keep the bed under the action:
  `"music": {"file": "../../assets/bed.wav", "gain_db": -22, "duck": true}`.
- **Safe zone:** text stays between `y` 0.12 and 0.75 and out of the right 230 px, where the
  Instagram interface sits. `"y": "auto"` already does that for captions.
- **Never post.** Rendering ends at `output/`; publishing is the user's step.
