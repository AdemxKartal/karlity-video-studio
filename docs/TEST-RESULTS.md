# Testergebnisse

Stand: 14.12.2026. Umgebung: Claude Code Cloud-Container, Ubuntu 24.04 (x86_64), 4 CPU-Kerne,
15 GB RAM, kein GPU. FFmpeg 6.1.1, uv 0.11.32, Node v22.23.5, whisper.cpp v1.9.6, HyperFrames 0.10.43.

Wiederholen:

```bash
bash scripts/smoke-test.sh --full     # alle 23 Prüfungen, ca. 5 min
bash scripts/smoke-test.sh            # nur Schnitt, Analyse, Titelkarte (18 Prüfungen, ca. 2,5 min)
```

`--keep` lässt den Arbeitsordner `projects/_smoke` mit Videos, Prüfbögen und `logs/NN.log` stehen.

## Testmaterial

Das Testvideo ist vollständig synthetisch und enthält kein echtes Bild- oder Tonmaterial:

- Bild: FFmpeg-Testbilder (`testsrc2`, `smptebars`), 1920×1080, 30 fps, 15 s, mit einem harten
  Szenenwechsel. Für den Hochformat-Test daraus ein 1080×1920-Ausschnitt.
- Sprache: vier englische Sätze der FFmpeg-Sprachsynthese (`flite`) mit Pausen dazwischen und einem
  eingebauten Füllwort („Um"), darunter leises Rauschen als Raumton:
  „Keep your hands up and your chin down. / Um, the jab sets up everything else. / Tap in, throw
  the cross and move your head. / Three rounds every single day."
- Musikbett und Soundeffekt: synthetische Töne. B-Roll: einfarbiges Bild.

Das prüft die gesamte Verarbeitungskette. **Nicht** geprüft ist damit alles, was echte Gesichter,
echte Stimmen und echte Gym-Akustik braucht (siehe „Nicht getestet").

## Ergebnis des vollständigen Laufs: 23 von 23 bestanden

| # | Prüfung | Ergebnis | Dauer | Messwert |
| --- | --- | --- | --- | --- |
| 1 | Umgebung vollständig (`setup.sh --check`) | bestanden | 2 s | alle Werkzeuge, Modelle, Browser vorhanden |
| 2 | Synthetisches 16:9-Quellvideo mit Sprache erzeugt | bestanden | 4 s | 1920×1080, 15 s |
| 3 | `reel.py probe` | bestanden | 0 s | Auflösung, fps, Farbraum, Tonspur erkannt |
| 4 | `reel.py transcribe` (whisper.cpp large-v3-turbo, zwei Durchläufe) | bestanden | 43 s | 15 s Ton → ca. 3× Echtzeit |
| 5 | Transkript: jedes Wort vorhanden, Zeiten innerhalb der Sprache | bestanden | 0 s | 29 von 29 Wörtern |
| 6 | `reel.py plan` (Pausen und Füllwörter schneiden) | bestanden | 0 s | 4 Segmente, 9,5 s aus 15 s |
| 7 | Schnittplan: Füllwort entfernt, kein Wort verloren | bestanden | 0 s | „Um" entfernt, 28 Wörter bleiben |
| 8 | Render mit Vorlage `boxing-talk` (Reframe, Captions, Hook-Card, Split-Screen-Einsatz, Musik, SFX) | bestanden | 10 s | 9,47 s Reel |
| 9 | `proof` Talk-Reel | bestanden | 2 s | 1080×1920, 30 fps, −14,1 LUFS, True Peak −4,5 dBFS |
| 10 | Caption-Sync: fertiges Reel erneut transkribiert, mit Caption-Zeiten verglichen | bestanden | 42 s | 28/28 Wörter gefunden, Median +0,007 s, 27 innerhalb 0,15 s, größte Abweichung 0,353 s |
| 11 | Render mit Vorlage `boxing-action` (Mittel-Crop, Hand-EDL, nur Hook, Ton unverändert) | bestanden | 4 s | 5,8 s Reel |
| 12 | `proof` Action-Reel | bestanden | 2 s | 1080×1920, 30 fps, −13,6 LUFS, True Peak −3,7 dBFS |
| 13 | Render `reframe: fit` (ganzes 16:9-Bild über unscharfem Hintergrund) | bestanden | 4 s | 1080×1920 |
| 14 | Hochformat-Quelle (1080×1920 rein, 1080×1920 raus) | bestanden | 4 s | Zoom 1,00, kein Beschnitt |
| 15 | `anonymize.py`: Modelle für Gesichtserkennung laden | bestanden | 0 s | YuNet + SFace laden; meldet korrekt „no faces" |
| 16 | `watch.py`: Transkript, Szenen-Standbilder, Kontaktbogen | bestanden | 7 s | 4 Zeilen, ≥ 6 Standbilder, `contact.jpg` |
| 17 | HyperFrames: 9:16-Titelkarte anlegen, prüfen, rendern | bestanden | 9 s | 1080×1920, 30 fps, 2 s |
| 18 | Titelkarte als `insert` in ein Reel gesetzt | bestanden | 5 s | 1080×1920 mit Ton |
| 19 | `motion-director`: `doctor` | bestanden | 3 s | – |
| 20 | `motion-director`: 9:16-Demo anlegen, Sound mischen, rendern | bestanden | 70 s | 1080×1920, 18,5 s mit Ton |
| 21 | `motionmaxxing`: Provider-Check, Lint, Beispiel rendern | bestanden | 14 s | 960×540 (Beispielformat), 2 s |
| 22 | `cinetic`, HyperFrames-Engine: Cues, Soundtrack, Endrender | bestanden | 22 s | 1080×1920, 5 s, alle Schritte „pass" |
| 23 | `cinetic`, Remotion-Engine: Cues, Soundtrack, Vorschau-Render | bestanden | 38 s | 1080×1920, 9 s, Probe „PASS" |

Zu Prüfung 10: Das eine Wort mit 0,35 s Abweichung ist „The", das erste Wort direkt nach einem
Schnitt. Die Caption erscheint dort früher, als die zweite Transkription den Wortanfang hört. Die
Prüfung verlangt Median ≤ 0,15 s und mindestens 90 % der Wörter innerhalb 0,15 s.

Zu Prüfung 16: Das Standardmodell von `watch.py` (faster-whisper `small`) hört bei der
synthetischen Stimme „the **job** sets up everything" statt „jab". Der Test prüft deshalb ganze
Phrasen. Für Schnittentscheidungen ist das genauere `reel.py transcribe` zuständig, das alle 29
Wörter richtig erkannt hat.

### Prüfbögen

Talk-Reel (Hook-Card oben, wortgenaue Captions, ab 5 s Split-Screen-Einsatz):

![Prüfbogen Talk-Reel](img/smoke-talk-pruefbogen.jpg)

Action-Reel (eine Hook-Zeile, keine Captions, harter Szenenwechsel bei 2,5 s):

![Prüfbogen Action-Reel](img/smoke-action-pruefbogen.jpg)

Beide Bögen wurden angesehen: keine schwarzen Frames, Hook im ersten Frame lesbar, Captions im
unteren Drittel innerhalb der sicheren Zone.

## Einzelprüfungen außerhalb des Smoke-Tests

| Prüfung | Ergebnis |
| --- | --- |
| `scripts/setup.sh`, erster Lauf (frischer Zustand, inkl. whisper.cpp-Build, ohne die schon vorhandenen Systempakete) | 62 s plus Modell-Download; Abschlussprüfung bestanden |
| `scripts/setup.sh`, zweiter und dritter Lauf | idempotent: nichts neu installiert, wenige Sekunden |
| Aufruf aus dem Elternordner (`bash karlity-video-studio/scripts/setup.sh`), wie ihn das Setup-Skript der Cloud-Umgebung nutzt | bestanden |
| Whisper-Modell und SFace-Modell: SHA-256 gegen die Herkunft | identisch |
| YuNet/SFace-ONNX gegen OpenCV Zoo | identisch |
| `npm audit` für das HyperFrames-CLI | 0 Befunde; Installation mit `ignore-scripts` funktioniert |
| `hyperframes doctor` | bestanden; optional fehlend: Kokoro-TTS, MusicGen, Docker |
| `hyperframes init` mit Unterpfad (`projects/<name>/title`) | legt das Projekt am angegebenen Ort an |
| HyperFrames-Telemetrie | `telemetryEnabled: false`; `init --skip-skills` schreibt nichts ins Home-Verzeichnis |
| `watch.py` mit direkter Video-URL (öffentliche Testdatei) | Download und Analyse funktionieren |
| `watch.py` mit YouTube-URL | **scheitert**: „Sign in to confirm you're not a bot" |
| `watch.py` mit Vimeo-URL | **scheitert**: Login verlangt |
| `voice_disguise.py` auf dem Testvideo | funktioniert (19 s) |
| `motion-director` `doctor` nach dem Pfad-Patch | bestanden aus `.claude/skills/` im Projekt |

Der erste vollständige Lauf des Smoke-Tests endete mit 20 von 22: Beide Fehlschläge waren Fehler
im Testskript (eine Prüfung wertete den erwarteten Exit-Code von `anonymize.py` als Fehler, die
andere verlangte vom kleinsten Whisper-Modell jedes einzelne Wort). Beide Prüfungen wurden
korrigiert, eine Hochformat-Prüfung kam dazu.

### Gefundener und behobener Fehler im Fremdcode

`reel.py transcribe` nahm für den Wortanfang auch die Zeitmarke von Satzzeichen. Die Marke eines
Punkts lag in der folgenden Pause, bis zu 1,1 s zu spät. Folge im Test: „else." fiel im Schnittplan
weg, „head." hatte die Länge null. Behoben, indem nur Zeitmarken echter Wort-Token zählen
(`docs/UPSTREAM.md`). Danach: 29 von 29 Wörtern richtig getaktet, kein Wort verloren.

## Nicht getestet

| Was | Warum |
| --- | --- |
| Gesichts-Reframe (`reframe: face`) und `anonymize.py` mit echten Gesichtern | Das Testvideo enthält kein Gesicht. Die Modelle laden, das Verhalten bei Kämpfern mit Kopfschutz, Bewegung und zwei Personen ist offen. |
| Deutsche Transkription (`--lang de`) | Die lokale Sprachsynthese spricht nur Englisch. Das Modell large-v3-turbo ist mehrsprachig. |
| Echte Gym-Akustik (Hall, Sandsack, Musik im Hintergrund) | nur leises synthetisches Rauschen als Raumton |
| HDR-/HLG-Material vom iPhone (`color: hlg`) | kein HDR-Testmaterial; der Fallback von `color: apple` auf `hlg` ist nur im Code geprüft |
| Lange Clips (mehrere Minuten) | Laufzeit hochgerechnet aus 15 s |
| Kostenpflichtige Dienste (HeyGen, ElevenLabs, Gemini, OpenAI, Cloud-Render) | keine Zugangsdaten, bewusst nicht aufgerufen |
| Installationszweige von `setup.sh` für `apt-get`, `uv` und Node.js | Diese Werkzeuge waren im Container schon vorhanden; die Zweige sind nur gelesen, nicht ausgeführt. |
| HyperFrames-Blöcke aus der Registry (`hyperframes add`) | nur das leere Beispielprojekt gerendert |

## Technische Einschränkungen

1. **Kein GPU.** Transkription läuft auf der CPU mit etwa 3× Echtzeit (`reel.py transcribe`, zwei
   Durchläufe): ein 60-s-Clip braucht rund 3 Minuten, 10 Minuten Rohmaterial rund eine halbe
   Stunde. HyperFrames und Remotion rendern im Software-Modus (Screenshot-Pfad); 3D/WebGL-Effekte
   sind langsam.
2. **Videoplattformen sperren Cloud-IPs.** YouTube und Vimeo verweigern den Download ohne Login,
   Instagram und TikTok verhalten sich erfahrungsgemäß gleich (hier nicht einzeln geprüft).
   Referenzvideos müssen als Datei nach `references/` geladen werden. Login-Cookies werden nicht
   verwendet.
3. **Gesichtsverfolgung folgt dem größten Gesicht.** Bei zwei Kämpfern springt der Ausschnitt.
   Für Sparring und Kämpfe `reframe: center` oder `fit` nehmen.
4. **macOS-Funktionen fehlen unter Linux:** `color: "apple"` (fällt auf die HLG-LUT zurück),
   Namensschild-Erkennung in `anonymize.py` (das mitgelieferte Programm war eine macOS-Binärdatei
   und wurde entfernt), `voice.py vo-local` (`say`), MLX-Modelle aus der HyperFrames-Doku.
5. **Container sind flüchtig.** Alles außerhalb von Git geht mit der Sitzung verloren, auch
   `input/`, `output/` und `projects/`. Fertige Reels vor Sitzungsende herunterladen. Modelle und
   Werkzeuge installiert `scripts/setup.sh` in einer neuen Sitzung neu (ca. 1 min plus 574 MB
   Modell-Download), sofern es als Setup-Skript der Umgebung eingetragen ist.
6. **Rendern braucht Netz.** HyperFrames-Kompositionen laden GSAP und Schriften von CDNs
   (jsDelivr, Google Fonts); `watch.py` lädt sein Modell beim ersten Lauf von Hugging Face.
7. **Nicht alles ist gepinnt.** `motion-director` ruft intern `npx hyperframes@0.8.77` auf,
   `cinetic` installiert seine Remotion-Abhängigkeiten pro Film mit `npm install` ohne Lockfile.
   Die direkten Pakete haben feste Versionsnummern, ihre Unterabhängigkeiten sind aber weder
   gesperrt noch per Hash geprüft (`docs/SECURITY-AUDIT.md`).
8. **Chrome läuft ohne Sandbox**, weil der Container als root arbeitet. Deshalb gilt die Regel,
   fremde Webseiten nur auf ausdrücklichen Wunsch zu laden.
9. **Die Studio-Regeln sind Text.** Sie stehen in `CLAUDE.md` und als Vermerke in den Skill-Texten.
   Technisch erzwungen ist nur das Abschalten der Telemetrie (Umgebungsvariablen und
   `hyperframes telemetry disable`).
10. **Kleine Whisper-Modelle verhören sich.** `watch.py` (Modell `small`) ist für das Sichten
    gedacht. Caption-Texte kommen aus `reel.py transcribe` und werden vor dem Rendern gelesen.
