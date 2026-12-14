# Installation und Einrichtung

Zielumgebung: Claude Code Cloud-Container, Ubuntu 24.04 (x86_64), 4 CPU-Kerne, 15 GB RAM, kein GPU.

## Kurzfassung

```bash
bash scripts/setup.sh           # alles Fehlende installieren (idempotent)
bash scripts/setup.sh --check   # nur prüfen, nichts ändern
bash scripts/smoke-test.sh      # Funktionstest (--full für alle Skills)
```

`scripts/setup.sh` prüft vor jedem Schritt, ob sein Ergebnis schon vorhanden ist. Ein zweiter Lauf
dauert wenige Sekunden. Optionen: `--no-models` überspringt die großen Modell-Downloads.

## Was das Setup-Skript tut

| # | Schritt | Ergebnis in dieser Umgebung | Prüfung |
| --- | --- | --- | --- |
| 1 | Systempakete: `ffmpeg`/`ffprobe`, `git`, `curl`, `cmake`, Compiler, `xz` (per `apt-get`, nur was fehlt) | bereits vorhanden: FFmpeg 6.1.1 mit libx264, libass, drawtext, lut3d, loudnorm, rubberband, flite | – |
| 2 | `uv` (führt die Python-Skripte mit eigenen, gesperrten Umgebungen aus) | bereits vorhanden: 0.11.32 | – |
| 3 | Node.js ≥ 22.19 (sonst offizielles Tarball von nodejs.org nach `/usr/local`) | bereits vorhanden: v22.23.5 | SHA-256 aus `SHASUMS256.txt` |
| 4 | **whisper.cpp v1.9.6** aus dem Quellcode bauen, `whisper-cli` nach `/usr/local/bin` | gebaut in ca. 60 s | Tag muss auf Commit `96ec4d98…` zeigen |
| 5 | **Whisper-Modell** `ggml-large-v3-turbo-q5_0.bin` (574 MB) nach `~/.cache/whisper.cpp/`; **SFace-Modell** (38 MB) für `anonymize.py` | geladen | SHA-256 |
| 5b | 19 Soundeffekte des `media-use`-Skills (1,1 MB) vom gepinnten HyperFrames-Commit | geladen | `scripts/sfx.sha256` |
| 6 | Python-Umgebungen der uv-Skripte (`watch.py`, `reel.py`, `anonymize.py`) vorbereiten | faster-whisper 1.2.1, yt-dlp 2026.12.12, numpy 2.5.5, Pillow 13.0.0, OpenCV 5.1.0 | `*.py.lock` mit Hashes |
| 6b | venv `~/.cache/karlity-studio/venv` (Python 3.12) mit den Modulen der Motion-Skills | 32 Pakete: numpy, scipy, soundfile, pyloudnorm, OpenCV, librosa, Pillow, fonttools … | `--require-hashes` |
| 7 | `npm ci`: HyperFrames-CLI 0.10.43 nach `node_modules/` | 81 Pakete installiert, `npm audit`: 0 Befunde | `package-lock.json`, Install-Skripte aus |
| 7b | HyperFrames-Telemetrie abschalten (`hyperframes telemetry disable`) | `telemetryEnabled: false` | – |
| 8 | Ordner `input output references assets projects styles` anlegen | vorhanden | – |
| 9 | Abschlussprüfung aller Werkzeuge, Modelle und des Browsers | bestanden | Exit-Code 1 bei Lücken |

Chrome/Chromium wird nicht installiert: Der Container bringt `/usr/bin/google-chrome` (Chromium
unter `/opt/pw-browsers`) mit; `scripts/studio-env.sh` zeigt HyperFrames und Remotion darauf. Fehlt
ein Browser, lädt `npx hyperframes browser ensure` den von HyperFrames gepinnten.

Beim ersten Lauf von `watch.py` lädt faster-whisper zusätzlich sein Modell von Hugging Face
(`small`: 464 MB, `tiny`: 75 MB) nach `~/.cache/huggingface/`.

## Was wo liegt

| Pfad | Inhalt | Überlebt neue Container |
| --- | --- | --- |
| Repository | Skills, Skripte, Lockfiles, Doku | ja (Git) |
| `node_modules/` | HyperFrames-CLI | nein, `npm ci` |
| `/usr/local/bin/whisper-cli` | whisper.cpp | nein, Neubau |
| `~/.cache/whisper.cpp/`, `~/.cache/huggingface/` | Modelle | nein, Download |
| `~/.cache/karlity-studio/venv` | Python-Module der Motion-Skills | nein |
| `~/.hyperframes/config.json` | Telemetrie-Schalter | nein |
| `input/`, `output/`, `projects/`, `references/`, `assets/` | Material | **nein – nicht in Git, selbst sichern** |

Ein frischer Container braucht für das vollständige Setup etwa 2–3 Minuten (davon ca. 60 s
whisper.cpp-Build, Rest Downloads).

## Automatisch in künftigen Sessions

Die Cloud-Umgebung „Video Studio" führt ein Setup-Skript aus, bevor Claude startet. Eingetragen
(seit 14.12.2026, änderbar in den Einstellungen der Umgebung) ist nur der Aufruf des Skripts aus
dem Repository:

```bash
if [ -f karlity-video-studio/scripts/setup.sh ]; then
  bash karlity-video-studio/scripts/setup.sh || echo "Studio-Setup unvollständig: scripts/setup.sh in der Session erneut ausführen"
fi
```

Das Skript läuft im Ordner über dem Repository-Checkout. Es darf fehlschlagen, ohne den Start der
Session zu verhindern. Voraussetzung: `scripts/setup.sh` liegt auf dem Branch, den die Session auscheckt.
Es läuft nur, wenn ein Container neu gebaut wird, nicht beim Fortsetzen einer Session. In einer
frischen Session ist der Eintrag noch nicht erprobt: Dort einmal `bash scripts/setup.sh --check`
ausführen. Meldet die Prüfung Lücken, `bash scripts/setup.sh` starten (steht auch in `CLAUDE.md`).

## Umgebung für Befehle

- `.claude/settings.json` setzt für alle Claude-Code-Befehle: `HYPERFRAMES_NO_TELEMETRY=1`,
  `DO_NOT_TRACK=1`, `HYPERFRAMES_SKIP_SKILLS=1`, `HYPERFRAMES_NO_UPDATE_CHECK=1`,
  `HYPERFRAMES_STANDALONE_CLI_VERSION=0.10.43`. Es enthält keine Berechtigungen.
- `source scripts/studio-env.sh` setzt dasselbe für beliebige Shells und zusätzlich `PATH` (venv,
  `node_modules/.bin`), `HYPERFRAMES_BROWSER_PATH`, `REMOTION_BROWSER`, `CHROMIUM_PATH`.

## Zugangsdaten (optional)

Für die Kernfunktionen (Schnitt, Captions, Titelkarten) sind keine Schlüssel nötig. Kostenpflichtige
Zusatzdienste (HeyGen, ElevenLabs, Gemini) lesen ihre Schlüssel aus Umgebungsvariablen oder einer
lokalen `.env`, die von Git ignoriert wird. Schlüssel nie in den Chat oder ins Repository schreiben;
in der Cloud über die Umgebungseinstellungen hinterlegen.

## Auf einem Mac

`brew install ffmpeg uv node whisper-cpp`, Modell wie in `scripts/setup.sh` laden, dann `npm ci`.
Die macOS-spezifischen Pfade der Skills (`videotoolbox`, `avconvert`, `say`) funktionieren dort wieder.
