#!/usr/bin/env bash
# Karlity Video Studio - smoke test with a synthetic video (no real footage needed).
#
#   scripts/smoke-test.sh           core: reel-editor, watch-video, HyperFrames title card + insert
#   scripts/smoke-test.sh --full    core + motion-director, motionmaxxing, cinetic (both engines)
#   scripts/smoke-test.sh --keep    keep the work folder (default: projects/_smoke, never committed)
#
# The test clip is generated with ffmpeg: 15 s of 1920x1080 test patterns with a moving box, a scene
# change, and four spoken sentences (flite text-to-speech) separated by pauses over quiet room tone.
# Every check prints PASS or FAIL; the script exits 1 if any check failed.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/studio-env.sh
source "$ROOT/scripts/studio-env.sh"
SK="$ROOT/.claude/skills"
REEL="$SK/reel-editor/scripts/reel.py"
WATCH="$SK/watch-video/scripts/watch.py"
HF="$ROOT/node_modules/.bin/hyperframes"
T="${SMOKE_DIR:-$ROOT/projects/_smoke}"
PY="$(command -v python3)"
FULL=0; KEEP=0
for a in "$@"; do case "$a" in --full) FULL=1 ;; --keep) KEEP=1 ;; *) echo "unknown option: $a" >&2; exit 2 ;; esac; done

pass=0; fail=0; results=()
check() {  # check "name" command...   (stdout+stderr of the command go to the step log)
  local name="$1"; shift
  local log="$T/logs/$(printf '%02d' $((pass + fail + 1))).log" t0=$SECONDS
  if "$@" >"$log" 2>&1; then pass=$((pass + 1)); results+=("PASS|$name|$((SECONDS - t0))s"); printf 'PASS  %-58s %3ss\n' "$name" "$((SECONDS - t0))"
  else fail=$((fail + 1)); results+=("FAIL|$name|$((SECONDS - t0))s"); printf 'FAIL  %-58s %3ss  (see %s)\n' "$name" "$((SECONDS - t0))" "$log"; tail -n 4 "$log" | sed 's/^/        /'; fi
}
spec() {  # spec FILE WIDTH HEIGHT FPS [audio]  -> exit 0 when the file matches
  "$PY" - "$@" <<'PYEOF'
import json, subprocess, sys
f, w, h, fps = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), float(sys.argv[4])
want_audio = len(sys.argv) > 5
j = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", f],
                              capture_output=True, text=True, check=True).stdout)
v = next(s for s in j["streams"] if s["codec_type"] == "video")
a = [s for s in j["streams"] if s["codec_type"] == "audio"]
n, d = v["r_frame_rate"].split("/")
got = (v["width"], v["height"], round(float(n) / float(d), 2))
print("got", got, "audio" if a else "no audio", "duration", j["format"]["duration"])
assert got == (w, h, round(fps, 2)), f"expected {(w, h, fps)}"
assert v["codec_name"] == "h264" and v["pix_fmt"] == "yuv420p", (v["codec_name"], v["pix_fmt"])
assert bool(a) or not want_audio, "audio stream missing"
PYEOF
}

rm -rf "$T"; mkdir -p "$T/logs" "$T/out"; cd "$T" || exit 1
echo "work folder: $T"

# ---- 0. environment -------------------------------------------------------------------------------
check "environment complete (setup.sh --check)" bash "$ROOT/scripts/setup.sh" --check

# ---- 1. synthetic source --------------------------------------------------------------------------
make_source() {
  local i=0 line ins=() graph=""
  while IFS= read -r line; do
    i=$((i + 1))
    ffmpeg -hide_banner -v error -y -f lavfi -i "flite=text='$line':voice=slt" -ar 48000 -ac 1 "s$i.wav" || return 1
  done <<'EOF'
Keep your hands up and your chin down.
Um, the jab sets up everything else.
Step in, throw the cross, and move your head.
Three rounds, every single day.
EOF
  local gaps=(0.6 1.2 0.9 1.1 0.8) k=0
  for i in 1 2 3 4; do
    ins+=(-f lavfi -t "${gaps[$((i - 1))]}" -i anullsrc=r=48000:cl=mono -i "s$i.wav"); graph+="[$k][$((k + 1))]"; k=$((k + 2))
  done
  ins+=(-f lavfi -t "${gaps[4]}" -i anullsrc=r=48000:cl=mono); graph+="[$k]"
  # speech at -6 dB over pink "room tone" at about -60 dB, so silences are not digital zero
  ffmpeg -hide_banner -v error -y "${ins[@]}" -f lavfi -i "anoisesrc=c=pink:r=48000:a=0.002:d=30" \
    -filter_complex "${graph}concat=n=$((k + 1)):v=0:a=1,volume=0.5[sp];[sp][$((k + 1))]amix=inputs=2:duration=first:normalize=0[a]" \
    -map "[a]" speech.wav || return 1
  local d h; d="$(ffprobe -v error -show_entries format=duration -of csv=p=0 speech.wav)"; h="$("$PY" -c "print(round($d/2, 3))")"
  ffmpeg -hide_banner -v error -y -f lavfi -i "testsrc2=s=1920x1080:r=30:d=$h" -f lavfi -i "smptehdbars=s=1920x1080:r=30:d=$h" -i speech.wav \
    -filter_complex "[0:v][1:v]concat=n=2:v=1:a=0,drawbox=x='mod(t*220,1720)':y=440:w=200:h=200:color=red@0.9:t=fill,format=yuv420p[v]" \
    -map "[v]" -map 2:a -c:v libx264 -preset veryfast -crf 20 -c:a aac -b:a 160k -shortest source_16x9.mp4 || return 1
  ffmpeg -hide_banner -v error -y -f lavfi -i "sine=f=110:d=20,volume=0.4" -f lavfi -i "sine=f=165:d=20,volume=0.3" -filter_complex amix=inputs=2 -ar 48000 bed.wav &&
  ffmpeg -hide_banner -v error -y -f lavfi -i "anoisesrc=d=0.4:c=pink:a=0.6,afade=t=out:d=0.4" -ar 48000 whoosh.wav &&
  ffmpeg -hide_banner -v error -y -f lavfi -i "color=c=0x1e293b:s=1080x960:d=1" -frames:v 1 broll.png &&
  spec source_16x9.mp4 1920 1080 30 audio
}
check "synthetic 16:9 source with speech generated" make_source

# ---- 2. reel-editor -------------------------------------------------------------------------------
check "reel.py probe" bash -c "'$REEL' probe source_16x9.mp4 | grep -q '\"width\": 1920'"
check "reel.py transcribe (whisper.cpp large-v3-turbo)" "$REEL" transcribe source_16x9.mp4 -o work --lang en
words_ok() {
  "$PY" - <<'PYEOF'
import json, re
w = json.load(open("work/words.json"))["words"]
text = " ".join(x["w"] for x in w).lower()
print(len(w), "words:", text)
for must in ("hands up", "jab sets up everything else", "throw the cross", "three rounds"):
    assert must in re.sub(r"[^a-z ]", "", text), f"missing: {must}"
long = [x for x in w if x["e"] - x["s"] > 1.2]
assert not long, f"word stretched across a pause: {long}"          # regression: punctuation-token timing
gaps = [b["s"] - a["e"] for a, b in zip(w, w[1:])]
assert sum(g > 0.5 for g in gaps) >= 3, f"pauses between sentences not found: {gaps}"
PYEOF
}
check "transcript: every word, timed inside the speech" words_ok
check "reel.py plan (auto cut: pauses + fillers)" "$REEL" plan work
plan_ok() {
  "$PY" - <<'PYEOF'
import json
e = json.load(open("work/edl.json"))["segments"]
t = open("work/cut_transcript.txt").read().lower()
kept = sum(b - a for a, b in e)
print(len(e), "segments,", round(kept, 2), "s kept")
assert 3 <= len(e) <= 6 and 7.5 < kept < 11.5, (len(e), kept)
assert " um" not in t.replace(",", " "), "filler not removed"
for w in ("down", "else", "head", "day"):
    assert w in t, f"sentence-final word lost in the cut: {w}"
PYEOF
}
check "cut plan: filler dropped, no word lost" plan_ok

preset() {  # preset NAME.json OUT.json  -> copy a styles/ preset and point it at the test clip
  "$PY" - "$ROOT/styles/$1" "$2" "$3" <<'PYEOF'
import json, sys
c = json.load(open(sys.argv[1])); c["source"] = "source_16x9.mp4"; c["out"] = sys.argv[3]; c["preset"] = "veryfast"
if "talk" in sys.argv[1]:
    c["rotate"] = 0
    c["hook"] = {"text": "The jab sets up everything", "start": 0, "end": 2.5, "style": "native_hook", "y": 0.17}
    c["inserts"] = [{"file": "broll.png", "at": 5.0, "dur": 1.2, "mode": "top"}]
    c["audio"] = {"chain": "radio", "lufs": -14}
    c["music"] = {"file": "bed.wav", "gain_db": -20, "duck": True}
    c["sfx"] = [{"file": "whoosh.wav", "at": 5.0, "gain_db": -12}]
else:
    c["edl"] = [[0.5, 3.0], [7.5, 10.8]]
json.dump(c, open(sys.argv[2], "w"), indent=1)
PYEOF
}
proof_ok() {  # proof_ok FILE  -> 1080x1920, 30 fps, -14 +-0.5 LUFS, true peak <= -1 dBFS
  "$REEL" proof "$1" | tee "$1.proof.json" | "$PY" -c "
import json, sys
p = json.load(sys.stdin); print(p)
assert p['spec_9x16_1080'] and p['fps'] == 30.0, p
assert abs(p['integrated_lufs'] + 14) <= 0.5, p['integrated_lufs']
assert p['true_peak_dbfs'] <= -1.0, p['true_peak_dbfs']"
}
render_talk() { preset boxing-talk.json talk.json out/01-talk.mp4 && "$REEL" render talk.json; }
check "render: boxing-talk preset (face reframe, captions, hook, split insert, music, sfx)" render_talk
check "proof: 1080x1920, 30 fps, -14 LUFS, true peak <= -1 dBFS" proof_ok out/01-talk.mp4
sync_ok() {  # re-transcribe the finished reel and compare with where the captions were placed
  "$REEL" transcribe out/01-talk.mp4 -o resync --lang en >/dev/null || return 1
  "$PY" - <<'PYEOF'
import json, re, statistics
norm = lambda s: re.sub(r"[^a-z']", "", s.lower())
cap = [(norm(w["w"]), w["s"]) for w in json.load(open("work/cut_words.json"))]
heard = [(norm(w["w"]), w["s"]) for w in json.load(open("resync/words.json"))["words"]]
d, j = [], 0
for word, t in cap:
    for k in range(j, min(j + 4, len(heard))):
        if heard[k][0] == word:
            d.append(heard[k][1] - t); j = k + 1; break
near = sum(abs(x) <= 0.15 for x in d)
print(f"matched {len(d)}/{len(cap)} words, {near} within 0.15 s, median offset {statistics.median(d):+.3f} s, worst {max(map(abs, d)):.3f} s")
assert len(d) >= 0.8 * len(cap), "too few caption words heard in the render"
assert abs(statistics.median(d)) <= 0.15, "captions are not in sync with the voice"
assert near >= 0.9 * len(d), "more than 10% of the captions are over 0.15 s off"
PYEOF
}
check "caption sync: re-transcribed reel vs caption times (median and 90% of words <= 0.15 s)" sync_ok
render_action() { preset boxing-action.json action.json out/02-action.mp4 && "$REEL" render action.json; }
check "render: boxing-action preset (center crop, hand EDL, hook only, audio untouched)" render_action
check "proof: action reel spec + loudness" proof_ok out/02-action.mp4
fit_cfg() { "$PY" -c "
import json; c = json.load(open('action.json')); c['reframe'] = 'fit'; c['out'] = 'out/03-fit.mp4'; c['edl'] = [[0.5, 3.0]]
json.dump(c, open('fit.json', 'w'))" && "$REEL" render fit.json && spec out/03-fit.mp4 1080 1920 30 audio; }
check "render: reframe 'fit' (whole 16:9 frame over blurred fill)" fit_cfg
vertical() {  # phone footage is already 9:16: it must come through uncropped
  ffmpeg -hide_banner -v error -y -i source_16x9.mp4 -t 4 -vf "crop=608:1080,scale=1080:1920,setsar=1" -c:v libx264 -preset veryfast -crf 20 -c:a copy source_9x16.mp4 || return 1
  "$PY" -c "
import json; c = json.load(open('action.json')); c.update(source='source_9x16.mp4', out='out/05-vertical.mp4', edl=[[0.5, 3.0]])
json.dump(c, open('vertical.json', 'w'))" && "$REEL" render vertical.json && spec out/05-vertical.mp4 1080 1920 30 audio; }
check "render: vertical phone source (1080x1920 in, 1080x1920 out)" vertical
models_ok() {  # the clip has no face: both ONNX models must load and the tool must say so cleanly
  local out; out="$("$SK/reel-editor/scripts/anonymize.py" source_16x9.mp4 out/anon.mp4 --start 0 --end 2 --ref-time 1 2>&1 || true)"
  echo "$out"; grep -q "no faces at --ref-time" <<<"$out"
}
check "anonymize.py: face detection + recognition models load" models_ok

# ---- 3. watch-video -------------------------------------------------------------------------------
watch_ok() {  # default model (faster-whisper small); it mishears single words of the robot voice, so check phrases
  "$WATCH" source_16x9.mp4 -o watch --lang en || return 1
  cat watch/transcript.txt
  [ -s watch/contact.jpg ] && [ -s watch/info.json ] && [ "$(find watch/frames -name '*.jpg' | wc -l)" -ge 6 ] &&
    [ "$(wc -l < watch/transcript.txt)" -ge 4 ] && grep -qi "hands up" watch/transcript.txt &&
    grep -qi "throw the cross" watch/transcript.txt && grep -qi "every single day" watch/transcript.txt
}
check "watch.py: transcript + scene stills + contact sheet (local file)" watch_ok

# ---- 4. HyperFrames -------------------------------------------------------------------------------
hf_title() {
  rm -rf title && "$HF" init title --example blank --resolution portrait --non-interactive --skip-skills >/dev/null || return 1
  "$PY" - <<'PYEOF'
import pathlib
p = pathlib.Path("title/index.html"); s = p.read_text()
s = s.replace('data-duration="10"', 'data-duration="2"').replace(">Title</h1>", ">ROUND 1</h1>").replace("font-size: 72px;", "font-size: 180px;")
s = s.replace("      // Example:", '      tl.fromTo("#title", { scale: 1.5 }, { scale: 1, duration: 0.35, ease: "power4.out" }, 0);\n      // Example:')
p.write_text(s)
PYEOF
  "$HF" check title && "$HF" render title -o out/title.mp4 --quiet && spec out/title.mp4 1080 1920 30
}
check "hyperframes: scaffold, check and render a 9:16 title card" hf_title
hf_insert() { "$PY" -c "
import json; c = json.load(open('action.json')); c['out'] = 'out/04-with-title.mp4'
c['inserts'] = [{'file': 'out/title.mp4', 'at': 0, 'dur': 1.5, 'mode': 'full'}]; c.pop('hook', None)
json.dump(c, open('title.json', 'w'))" && "$REEL" render title.json && spec out/04-with-title.mp4 1080 1920 30 audio; }
check "reel.py: HyperFrames title card inserted into a reel" hf_insert

# ---- 5. motion skills (--full) ----------------------------------------------------------------------
if [ "$FULL" -eq 1 ]; then
  check "motion-director: doctor" node "$SK/motion-director/scripts/doctor.mjs"
  md_demo() { node "$SK/motion-director/scripts/scaffold.mjs" md --demo launch-hype --aspect 9:16 && ( cd md && node "$SK/motion-director/scripts/sound.mjs" cues.json ) &&
              "$HF" render md -o out/md.mp4 --quality draft --quiet && spec out/md.mp4 1080 1920 30 audio; }
  check "motion-director: scaffold 9:16 demo, sound mix, render" md_demo
  mm_demo() { bash "$SK/motionmaxxing/scripts/providers.sh" | grep -q '"ready": true' &&
              node "$SK/motionmaxxing/scripts/lint.mjs" "$SK/motionmaxxing/examples/phone/index.html" &&
              node "$SK/motionmaxxing/scripts/render.mjs" "$SK/motionmaxxing/examples/phone/index.html" out/mm.mp4 --to 2 --scale 0.5 --preset veryfast && spec out/mm.mp4 960 540 30; }
  check "motionmaxxing: providers, lint, render example" mm_demo
  cin() { rm -rf "cin-$1" && bash "$SK/cinetic/scripts/new-film.sh" "cin-$1" --engine "$1" --fps 30 --bpm 120 --size 1080x1920 --name "smoke-$1" &&
          ( cd "cin-$1" && npm run --silent cues && npm run --silent audio && npm run --silent "$2" ) && spec "cin-$1/out/$3" 1080 1920 30 audio; }
  check "cinetic: HyperFrames engine (cues, soundtrack, final render)" cin hyperframes render film.mp4
  check "cinetic: Remotion engine (cues, soundtrack, preview render)" cin remotion render:preview preview.mp4
fi

# ---- summary --------------------------------------------------------------------------------------
printf '%s\n' "${results[@]}" > "$T/results.txt"
echo; echo "$pass passed, $fail failed  (logs: $T/logs)"
if [ "$KEEP" -eq 0 ] && [ "$fail" -eq 0 ]; then rm -rf "$T"; fi
[ "$fail" -eq 0 ]
