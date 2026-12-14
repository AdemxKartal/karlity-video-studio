# Karlity Video Studio

KI-Schnittstudio für authentische Boxing-Videos als Instagram Reels (9:16, 1080×1920, 30 fps,
−14 LUFS). Gedacht für Claude Code (Cloud oder lokal): Die Skills unter `.claude/skills/` schneiden
Rohmaterial, setzen Captions und bauen Titelkarten – alles lokal im Container.

## Start

```bash
bash scripts/setup.sh        # installiert FFmpeg, uv, Node 22, whisper.cpp, Modelle, HyperFrames
```

```bash
bash scripts/smoke-test.sh   # Funktionstest mit synthetischem Video
```

Danach Rohmaterial nach `input/` legen und Claude zum Beispiel bitten:
„Schneide `input/pratzen.mp4` zu einem Action-Reel" oder „Analysiere `references/ref.mp4`".

## Wo steht was

| Datei | Inhalt |
| --- | --- |
| [`CLAUDE.md`](CLAUDE.md) | Skills, Workflows und die Studio-Regeln (lädt Claude automatisch) |
| [`docs/SETUP.md`](docs/SETUP.md) | Installationsschritte, Cloud-Umgebung, Zugangsdaten |
| [`docs/TEST-RESULTS.md`](docs/TEST-RESULTS.md) | Testergebnisse und technische Einschränkungen |
| [`docs/SECURITY-AUDIT.md`](docs/SECURITY-AUDIT.md) | Sicherheitsprüfung der Skills und Abhängigkeiten |
| [`docs/UPSTREAM.md`](docs/UPSTREAM.md) | Herkunft, Commits, Lizenzen und alle Änderungen am Fremdcode |
| [`styles/README.md`](styles/README.md) | Vorlagen und Regeln für Boxing-Reels |

## Hinweise

- **Das Repository ist öffentlich.** Rohmaterial, Renderings, Referenzen, Assets und Zugangsdaten
  sind per `.gitignore` ausgeschlossen und gehören nicht in Commits.
- Die Skills sind Fremdcode (MIT bzw. Apache-2.0), auf feste Commits gepinnt. Lizenzen:
  `.claude/skills/_licenses/`.
- Veröffentlicht wird nichts automatisch: Das Studio rendert Dateien nach `output/`, posten ist
  Sache des Nutzers.
