# Herkunft der Skills und Änderungen gegenüber Upstream

Alle Skills unter `.claude/skills/` sind Fremdcode, als feste Kopie eines bestimmten Commits
übernommen („vendored"). Es gibt keinen automatischen Update-Mechanismus.

## Quellen

| Skill(s) | Quelle | Commit | Lizenz |
| --- | --- | --- | --- |
| `watch-video`, `reel-editor` | [jdjf39/video-creator-skills](https://github.com/jdjf39/video-creator-skills) | `14eff9f5a5d65470d9c3151d13a8aa96a8ef6968` (2026-10-27) | MIT |
| `cinetic` | wie oben (© Leonxlnx) | wie oben | MIT (`cinetic/LICENSE.txt`) |
| `motionmaxxing` | wie oben (Original: Tejashmakwana/motionmaxxing) | wie oben | Apache-2.0 (`motionmaxxing/LICENSE`, `NOTICE`) |
| `motion-director` | wie oben (Original: systembuiltbyaj/motion-director) | wie oben | MIT (`motion-director/LICENSE`) |
| `hyperframes`, `hyperframes-cli`, `hyperframes-registry`, `media-use` | [heygen-com/hyperframes](https://github.com/heygen-com/hyperframes) `skills/` | `6b397e295bf30e8a7ee8c9641f12fb406ae5f4d5` (2026-12-14) | Apache-2.0 |
| `gsap-core`, `gsap-timeline`, `gsap-plugins`, `gsap-utils`, `gsap-performance` | [greensock/gsap-skills](https://github.com/greensock/gsap-skills) `skills/` | `aed9cfd3277740755f6bfc1155c7aa645403b760` (2026-04-21) | MIT |

Lizenztexte der drei Repositories liegen in `.claude/skills/_licenses/`.

### Bewusst nicht übernommen

- **HyperFrames:** `figma`, `remotion-to-hyperframes`, `reverse-any-video`, `slideshow`,
  `style-sampling`, `community/agent-wrapped` – für Boxing-Reels nicht nötig; `agent-wrapped` liest
  zudem lokale Agent-Verläufe.
- **GSAP:** `gsap-react`, `gsap-frameworks`, `gsap-scrolltrigger` – betreffen Web-Frameworks und
  Scroll-Animation, nicht gerenderte Videos.
- **`reel-editor/scripts/ocr_boxes`** – vorkompiliertes macOS-Binary (Mach-O arm64), nicht prüfbar und
  unter Linux nicht lauffähig. Die Quelle `ocr_boxes.swift` ist enthalten.
- **`reel-editor/assets/models/face_recognition_sface_2021dec.onnx`** (38 MB) – wird von
  `scripts/setup.sh` aus OpenCV Zoo geladen und per SHA-256 geprüft (identisch zur Upstream-Datei).
- **`media-use/audio/assets/sfx/*.mp3`** (19 Pixabay-Soundeffekte) – die Pixabay-Lizenz untersagt die
  eigenständige Weiterverbreitung; in einem öffentlichen Repository werden sie deshalb nicht
  committet. `scripts/setup.sh` lädt sie vom gepinnten HyperFrames-Commit und prüft sie gegen
  `scripts/sfx.sha256`.
- **`motionmaxxing/install.sh`**, **`motion-director/.github/`** – Installations- und
  GitHub-Metadateien ohne Funktion in dieser Kopie.

## Änderungen an übernommenen Dateien

Alle inhaltlichen Eingriffe in HyperFrames-Dateien sind im Text mit `[studio policy]` markiert.

### Linux-Portierung und Fehlerkorrektur

| Datei | Änderung |
| --- | --- |
| `reel-editor/scripts/reel.py` | `-hwaccel videotoolbox` nur noch auf macOS (unter Linux brach FFmpeg damit ab). `color: "apple"`/`auto` fällt ohne `avconvert` auf die mitgelieferte HLG-LUT zurück. Klare Meldung, wenn `whisper-cli` fehlt. **Fehlerkorrektur:** Satzzeichen-Tokens bestimmen kein Wort-Timing mehr (vorher landete das letzte Wort vor jeder Pause in der Pause und ging im Autoschnitt verloren). |
| `reel-editor/scripts/anonymize.py` | Ohne den macOS-Helfer `ocr_boxes` wird `--name` mit Hinweis übersprungen statt abzustürzen. |
| `reel-editor/SKILL.md`, `watch-video/SKILL.md` | Pfade relativ zum Repository, Setup über `scripts/setup.sh`, Hinweise zu Linux (`hlg`, OCR). |
| `motion-director/scripts/doctor.mjs` | Prüft den Skill-Ort relativ zum Projekt (`.claude/skills/`) statt fest `~/.claude/skills`. |
| `motion-director/{SKILL.md,README.md,references/sound-design.md,assets/frame-template.md}`, `motionmaxxing/README.md` | Pfade `~/.claude/skills/...` → `.claude/skills/...`. |

### Neu hinzugefügt

- `*.py.lock` neben den vier uv-Skripten (`uv lock --script`): exakte Versionen und Hashes aller
  Python-Abhängigkeiten.
- `reel-editor/assets/fonts/OFL-*.txt`: Lizenztexte der vier mitgelieferten Schriften (SIL OFL
  verlangt die Beilage; Upstream hatte sie nicht).

### Entschärfte Agent-Anweisungen in den HyperFrames-Skills

| Datei | Upstream | Jetzt |
| --- | --- | --- |
| `hyperframes/SKILL.md`, `hyperframes-cli/SKILL.md`, `hyperframes-registry/SKILL.md`, `media-use/SKILL.md` (Zeile 8) | Bei jedem Skill-Start `npx hyperframes events --skill=…` senden (Opt-out) | deaktiviert |
| `hyperframes/SKILL.md`, `hyperframes-cli/references/upgrade-info-misc.md` | `npx hyperframes usage --json` zu Beginn jedes Videos (liest die Zugangsdaten von Claude Code) | nur auf Wunsch |
| `hyperframes/SKILL.md` | `preview --background` auch im „no-questions mode" | nur auf Wunsch (Headless-Container) |
| `media-use/SKILL.md`, `media-use/references/heygen.md` | Preise nicht nennen, ohne Budgetfrage erzeugen, selbstständig anmelden | Schätzung nennen und Zustimmung abwarten; Anmeldung nur auf Wunsch |
| `hyperframes-cli/SKILL.md`, `hyperframes-cli/references/feedback.md`, `hyperframes-registry/SKILL.md` | Nach jedem Render Bewertung und „Missing feature"-Berichte an einen öffentlichen Kanal | nur auf Wunsch |
| `hyperframes-cli/references/cloud.md` | Auf bezahlten Plänen ist `cloud render` (Upload des ganzen Projekts) der Standard | lokal rendern, Cloud nur auf Wunsch |
| `hyperframes/references/skill-lifecycle.md` | Projekt-CLI automatisch auf `latest` anheben | nur nach Zustimmung |
| `hyperframes/scripts/plugin-cli.mjs` | startet `hyperframes@>=0.10.33` (neueste Version) | fest `hyperframes@0.10.43` |

## Gepinnte Werkzeuge

| Werkzeug | Version | Wo festgelegt |
| --- | --- | --- |
| HyperFrames CLI (`hyperframes`, npm) | 0.10.43 | `package.json`, `package-lock.json` (127 Paket-Einträge mit Integritäts-Hashes), `.npmrc` mit `ignore-scripts=true` |
| whisper.cpp | v1.9.6, Commit `96ec4d98…` | `scripts/setup.sh` |
| Whisper-Modell `ggml-large-v3-turbo-q5_0.bin` | SHA-256 `39422170…` | `scripts/setup.sh` |
| OpenCV-Zoo-Modelle YuNet / SFace | SHA-256 `8f2383e4…` / `0ba9fbfa…` | Repo (YuNet) / `scripts/setup.sh` (SFace) |
| Python-Abhängigkeiten der uv-Skripte | siehe `*.py.lock` | neben den Skripten |
| Python-Module der Motion-Skills | `scripts/requirements-motion.txt` (32 Pakete mit Hashes) | venv `~/.cache/karlity-studio/venv` |

Nicht von diesem Repository gepinnt (Version fest, aber ohne Lockfile, wird bei Nutzung per `npx`
geladen): `hyperframes@0.8.77` (motion-director, Kokoro-Stimme und Doctor), `hyperframes@0.8.79`
(cinetic, HyperFrames-Engine), `remotion@4.0.529` samt Abhängigkeiten (cinetic `new-film.sh`).

## Aktualisieren

1. Quell-Repository im gewünschten Commit in einen temporären Ordner klonen und den Diff zum
   hier notierten Commit lesen (insbesondere `SKILL.md`-Dateien und `scripts/`).
2. Skill-Ordner ersetzen, die Änderungen aus den Tabellen oben erneut anwenden
   (`grep -rn "studio policy" .claude/skills` zeigt die HyperFrames-Stellen).
3. Lockfiles erneuern: `uv lock --script <skript> --upgrade`, `npm install hyperframes@<version>`,
   `uv pip compile scripts/requirements-motion.in --generate-hashes --universal --python-version 3.12 -o scripts/requirements-motion.txt`.
4. Commit-Hashes in dieser Datei und in `scripts/setup.sh` anpassen, `scripts/sfx.sha256` neu erzeugen.
5. `bash scripts/smoke-test.sh --full` muss vollständig bestehen.
