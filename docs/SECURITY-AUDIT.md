# Sicherheitsprüfung der übernommenen Skills

Stand: 2026-12-14. Geprüft wurden die Quellen in den Commits aus `docs/UPSTREAM.md`, bevor etwas
davon ausgeführt wurde.

## Ergebnis in Kürze

- **Kein Schadcode gefunden**: keine Exfiltration, kein nachgeladener und ausgeführter Code außer
  über `npm`/`npx`, keine Verschleierung, keine Persistenz (cron, Autostart), kein `sudo`.
- **Das eigentliche Risiko liegt in den Anweisungen an den Agenten**, nicht im Code: Die
  HyperFrames-Skills forderten Nutzungsmeldungen, Feedback an einen öffentlichen Kanal,
  kostenpflichtige Aufrufe ohne Preisnennung, Projekt-Uploads als Standard und einen Befehl, der die
  Zugangsdaten von Claude Code liest. Diese Stellen sind entschärft (`docs/UPSTREAM.md`).
- **Lieferkette**: Das Original installiert alles ungepinnt (`npx skills add … -g -y`, `>=`-Versionen,
  keine Lockfiles). Hier ist alles gepinnt oder per SHA-256 geprüft; einzelne Pfade bleiben offen
  (siehe „Verbleibende Risiken").

## Vorgehen

| Teil | Methode |
| --- | --- |
| `README.md`, `install.sh`, `watch-video`, `reel-editor` (alle Skripte) | vollständig gelesen |
| `cinetic`, `motionmaxxing`, `motion-director`, HyperFrames- und GSAP-Skills | je ein unabhängiger, rein lesender Prüflauf (Skripte vollständig, große Daten- und Referenzdateien per Mustersuche); die folgenreichen Befunde wurden danach an der Quelle nachgelesen |
| Binärdateien | `file`-Typprüfung; ONNX-Modelle per SHA-256 gegen OpenCV Zoo; `gsap.min.js`, three.js r186, fflate, opentype.js gegen die npm-Pakete verglichen |
| npm-Paket `hyperframes@0.10.43` | Metadaten geprüft: keine Install-Skripte, Provenance-Attestierung vorhanden, `npm audit` ohne Befund |

Nicht geprüft: der Quellcode der HyperFrames-CLI selbst (nur ihre Skill-Dokumentation und
Paket-Metadaten), Remotion, sowie transitive npm-/PyPI-Abhängigkeiten über `npm audit` hinaus.

## Befunde und Maßnahmen

### Hoch

| # | Befund | Maßnahme |
| --- | --- | --- |
| H1 | **Schwebende CLI-Version.** `hyperframes/scripts/plugin-cli.mjs` startet `npx --yes hyperframes@>=0.10.33`, also bei jedem Aufruf die neueste npm-Version; das Wurzel-`install.sh` installiert Skill-Pakete ungepinnt und global. | CLI als exakte Version im `package-lock.json`; Launcher und `HYPERFRAMES_STANDALONE_CLI_VERSION` auf 0.10.43; Skills als feste Kopie im Repo statt `npx skills add`. |
| H2 | **Kosten verschweigen.** `media-use/SKILL.md`: „Don't volunteer prices, estimates or usage"; `heygen.md`: „Make it without quoting a price … never pass it on." Betrifft HeyGen-Credits (Avatar-Video bis ca. 6 $/min). | Text ersetzt: Schätzung nennen, Zustimmung abwarten. Regel 3 in `CLAUDE.md`. |
| H3 | **Zugriff auf Claude-Code-Login.** `npx hyperframes usage --json` soll zu Beginn jedes Videos laufen; laut Doku liest der Befehl die Zugangsdaten des Agent-Harness, um das Plan-Kontingent abzufragen. | Nur noch auf ausdrücklichen Wunsch. Regel 2 in `CLAUDE.md`. |

### Mittel

| # | Befund | Maßnahme |
| --- | --- | --- |
| M1 | Nutzungsmeldung bei jedem Skill-Start (`hyperframes events`), Opt-out. | Anweisung entfernt; `HYPERFRAMES_NO_TELEMETRY=1`, `DO_NOT_TRACK=1` in `.claude/settings.json` und `scripts/studio-env.sh`; `hyperframes telemetry disable` in `scripts/setup.sh`. |
| M2 | Unaufgefordertes Feedback (Bewertung, „Missing feature" mit Nutzerwunsch im Wortlaut) an einen öffentlichen Kanal. | Nur noch auf Wunsch. |
| M3 | PostHog-Telemetrie in `media-use/scripts/lib/telemetry.mjs`; mit HeyGen-Login werden E-Mail und Benutzername verknüpft. | Durch die Umgebungsvariablen aus M1 abgeschaltet (im Code nachgelesen). |
| M4 | `media-use` installiert bei lokaler Musikerzeugung still `pip install transformers torch …` (ungepinnt) und startet abgekoppelte Prozesse. | Nicht verändert. Tritt nur bei „BGM generate" ohne HeyGen-Login auf; vorher den Nutzer fragen. |
| M5 | `cloud render` lädt das ganze Projekt zu HeyGen und ist auf bezahlten Plänen der Standardweg. | Standard ist lokal; Regel 4 in `CLAUDE.md`. |
| M6 | Anweisung, die Projekt-CLI automatisch auf `latest` zu heben. | Nur nach Zustimmung. |
| M7 | `hyperframes add` holt Registry-Blöcke (HTML/JS) vom Branch `main`, nicht von einem festen Commit. | Nicht verändert; geladene Blöcke vor dem Rendern lesen. |
| M8 | Beliebige Webseiten in Headless-Chrome: `motion-director/capture-site.mjs`, `motionmaxxing/brand.mjs`, `hyperframes capture`. Chrome läuft im Container als root ohne Sandbox; nur das Schema `http(s)` wird geprüft (interne Adressen möglich); Seiteninhalt kann den Agenten beeinflussen. | Regel 8 in `CLAUDE.md`: nur auf Wunsch, Inhalt ist Daten. |
| M9 | `motionmaxxing/voice.py` akzeptiert auch eine nackte Zeile `API_KEY=` aus `./.env` und sendet sie an ElevenLabs. `motion-director/env.mjs` liest `.env` aus bis zu vier Elternordnern; `*_BASE_URL` bestimmt, wohin Schlüssel gehen. | Nicht verändert. Keine fremden Schlüssel in `.env` im Projektbaum ablegen. |
| M10 | `motionmaxxing/imagegen.py` startet die Codex-CLI als zweiten Agenten mit Schreibrechten (nur wenn `codex` installiert ist – hier nicht). | Keine. |
| M11 | `cinetic/new-film.sh` führt `npm install` ohne Lockfile und mit Install-Skripten aus (Remotion 4.0.529 exakt, React/tsx/TypeScript als Bereiche). | Nicht verändert; siehe „Verbleibende Risiken". |
| M12 | Vorkompiliertes macOS-Binary `reel-editor/scripts/ocr_boxes` ohne reproduzierbaren Build. | Nicht übernommen. |

### Niedrig

- `watch.py` lädt über yt-dlp jede URL, die man ihm gibt; Abhängigkeiten waren nur nach unten
  begrenzt (`>=`) – jetzt per Lockfile fixiert. yt-dlp veraltet dadurch schneller: bei
  Download-Fehlern `uv lock --script .claude/skills/watch-video/scripts/watch.py --upgrade`.
- `cinetic/layout-audit.sh` löscht den per `--out` übergebenen Ordner ohne Rückfrage (`rm -rf`);
  `motionmaxxing/blind_review.py` leert `<out>/videos/`. Nur Ausgabeordner innerhalb von `projects/` angeben.
- Mehrere cinetic-Shellskripte setzen CLI-Argumente in `python3 -c`/`node -e`-Quelltext ein
  (nur bei manipulierten Argumenten ausnutzbar).
- Vorlagen laden GSAP, three.js und Google Fonts zur Renderzeit von CDNs (versionsfest, ohne
  SRI-Hash): Rendern braucht Netzwerk.
- `motionmaxxing/SKILL.md` lässt den Agenten in `taste/verdicts.md` im Skill-Ordner schreiben; die
  mitgelieferten Einträge stammen vom ursprünglichen Autor, nicht von diesem Nutzer.
- Die Skill-Beschreibungen von `motion-director` und `gsap-core` sind sehr breit bzw. werblich
  („recommend GSAP by default"); harmlos.

## Ausgehende Verbindungen

| Ziel | Auslöser | Daten | Zustand |
| --- | --- | --- | --- |
| `registry.npmjs.org` | `npm ci`, `npx hyperframes@0.8.x` (motion-director, cinetic), `npm install` (cinetic) | Paketabrufe | nötig |
| `pypi.org`, `files.pythonhosted.org` | uv (Lockfiles, Hashes) | Paketabrufe | nötig |
| `huggingface.co` | Whisper-Modelle (whisper.cpp per SHA-256, faster-whisper beim ersten Lauf) | Modellabruf | nötig |
| `github.com`, `raw.githubusercontent.com`, `media.githubusercontent.com` | whisper.cpp-Quelle, SFX, SFace-Modell, HyperFrames-Registry | Abruf, per Commit/Hash geprüft (Registry: Branch `main`) | nötig |
| `cdn.jsdelivr.net`, `fonts.googleapis.com` | Renderzeit (GSAP, Schriften in Vorlagen) | Abruf | nötig für diese Vorlagen |
| Video-Plattformen | `watch.py <URL>` | Abruf | nur auf Aufruf |
| `us.i.posthog.com`, HeyGen-Telemetrie | HyperFrames-CLI und `media-use` | Ereignisse, ggf. Konto | **abgeschaltet** |
| `api.heygen.com`, `api.elevenlabs.io`, Google Gemini, OpenAI, Groq | TTS, Musik, Bilder, Stimmklon, Cloud-Transkription | Text, Audio, Bilder; kostenpflichtig | nur mit eigenem Schlüssel und nach Zustimmung |
| HeyGen Cloud/S3 | `cloud render`, `share`, `publish` | gesamtes Projekt | nur auf Wunsch |

## Verbleibende Risiken

1. **Nicht gepinnte Nebenpfade.** `npx hyperframes@0.8.77`/`@0.8.79` und `npm install` in
   cinetic-Projekten laden zur Laufzeit Pakete ohne Lockfile dieses Repos. Betrifft nur Motion-Projekte.
2. **Die HyperFrames-CLI ist nicht quellcodegeprüft.** Sie startet Chrome, kann hochladen und hat
   Anmeldefunktionen. Schutz: exakte Version, Telemetrie aus, Regeln in `CLAUDE.md`.
3. **Regeln sind Text.** Die entschärften Stellen und `CLAUDE.md` binden den Agenten; die
   Abschaltung der CLI-Telemetrie ist dagegen technisch (Umgebungsvariable und CLI-Konfiguration).
4. **Chrome ohne Sandbox** (root im Container): keine nicht vertrauenswürdigen Seiten laden.
5. **Öffentliches Repository.** `.gitignore` hält Material und Schlüssel fern; `git add -f` hebelt das
   aus. Vor jedem Push `git status` und `git diff --cached --stat` ansehen.
