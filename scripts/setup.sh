#!/usr/bin/env bash
# Karlity Video Studio - idempotent environment setup for Linux cloud containers (Ubuntu/Debian).
#
#   scripts/setup.sh              install everything that is missing, then verify
#   scripts/setup.sh --no-models  skip the large model downloads (~610 MB)
#   scripts/setup.sh --check      verify only, change nothing (exit 1 if something is missing)
#
# Safe to run again at any time: every step first checks whether its result already exists.
# Everything fetched from the network is pinned (git commit, npm lockfile, uv lockfiles) or
# verified against a SHA-256 recorded below.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS="$ROOT/.claude/skills"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}"

# ---- pinned versions ---------------------------------------------------------------------------
NODE_MIN="22.19.0"                       # required by the HyperFrames CLI
NODE_INSTALL_VERSION="v22.23.5"          # only used when no suitable Node is present
WHISPER_CPP_REPO="https://github.com/ggml-org/whisper.cpp.git"
WHISPER_CPP_TAG="v1.9.6"
WHISPER_CPP_COMMIT="96ec4d9823e9d0211944172da35f9f29134af990"
WHISPER_MODEL="ggml-large-v3-turbo-q5_0.bin"
WHISPER_MODEL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$WHISPER_MODEL"
WHISPER_MODEL_SHA256="394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2"
SFACE_MODEL="face_recognition_sface_2021dec.onnx"   # only needed by reel-editor/scripts/anonymize.py
SFACE_URL="https://media.githubusercontent.com/media/opencv/opencv_zoo/main/models/face_recognition_sface/$SFACE_MODEL"
SFACE_SHA256="0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79"
# HyperFrames skills are vendored from this commit; its 19 Pixabay sound effects are not committed to
# this (public) repository because the Pixabay licence forbids standalone redistribution. They are
# fetched from the upstream repository instead and verified against scripts/sfx.sha256.
HYPERFRAMES_COMMIT="6b397e295bf30e8a7ee8c9641f12fb406ae5f4d5"
SFX_BASE="https://raw.githubusercontent.com/heygen-com/hyperframes/$HYPERFRAMES_COMMIT/skills/media-use/audio/assets/sfx"

MODELS=1; CHECK_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --no-models) MODELS=0 ;;
    --check)     CHECK_ONLY=1 ;;
    -h|--help)   sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

log()  { printf '\033[1m==> %s\033[0m\n' "$*"; }
ok()   { printf '    ok    %s\n' "$*"; }
skip() { printf '    skip  %s\n' "$*"; }
warn() { printf '    WARN  %s\n' "$*" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }
as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; elif have sudo; then sudo "$@"; else return 1; fi; }
ver_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" = "$2" ]; }   # ver_ge HAVE WANT
sha_ok() { [ -f "$1" ] && [ "$(sha256sum "$1" | cut -d' ' -f1)" = "$2" ]; }

# Directory for user-level binaries (whisper-cli): /usr/local/bin when writable, else ~/.local/bin.
if [ -w /usr/local/bin ]; then BIN=/usr/local/bin; else BIN="$HOME/.local/bin"; fi
export PATH="$BIN:$HOME/.local/bin:$PATH"

fetch_verified() {  # fetch_verified URL DEST SHA256
  local url="$1" dest="$2" sha="$3"
  if sha_ok "$dest" "$sha"; then ok "$(basename "$dest") (checksum verified)"; return 0; fi
  mkdir -p "$(dirname "$dest")"
  curl -fL --retry 4 --retry-delay 2 --retry-all-errors -sS -o "$dest.part" "$url"
  if ! sha_ok "$dest.part" "$sha"; then
    rm -f "$dest.part"; warn "checksum mismatch for $url - file discarded"; return 1
  fi
  mv "$dest.part" "$dest"; ok "$(basename "$dest") downloaded and verified"
}

# ---- 1. system packages ------------------------------------------------------------------------
install_system_packages() {
  log "System packages (ffmpeg, ffprobe, build tools)"
  local pkgs=()
  have ffmpeg && have ffprobe || pkgs+=(ffmpeg)
  have git   || pkgs+=(git)
  have curl  || pkgs+=(curl ca-certificates)
  have cmake || pkgs+=(cmake)
  have g++ && have make || pkgs+=(build-essential)
  have xz    || pkgs+=(xz-utils)
  if [ "${#pkgs[@]}" -eq 0 ]; then ok "all present"; return 0; fi
  if ! have apt-get; then warn "no apt-get here; install manually: ${pkgs[*]}"; return 1; fi
  as_root env DEBIAN_FRONTEND=noninteractive apt-get update -qq
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${pkgs[@]}"
  ok "installed: ${pkgs[*]}"
}

# ---- 2. uv (runs the Python skill scripts with their own locked environments) --------------------
install_uv() {
  log "uv"
  if have uv; then ok "$(uv --version)"; return 0; fi
  if have pipx; then pipx install uv
  else python3 -m pip install --user --quiet uv 2>/dev/null \
    || python3 -m pip install --user --quiet --break-system-packages uv; fi
  have uv && ok "$(uv --version)"
}

# ---- 3. Node.js >= 22.19 -------------------------------------------------------------------------
install_node() {
  log "Node.js >= $NODE_MIN"
  if have node && ver_ge "$(node --version | sed 's/^v//')" "$NODE_MIN"; then ok "node $(node --version)"; return 0; fi
  local arch; case "$(uname -m)" in x86_64) arch=x64 ;; aarch64|arm64) arch=arm64 ;; *) warn "unsupported CPU $(uname -m)"; return 1 ;; esac
  local name="node-$NODE_INSTALL_VERSION-linux-$arch" base="https://nodejs.org/dist/$NODE_INSTALL_VERSION"
  local prefix="${NODE_PREFIX:-/usr/local}" tmp; tmp="$(mktemp -d)"
  curl -fL --retry 4 -sS -o "$tmp/$name.tar.xz" "$base/$name.tar.xz"
  curl -fL --retry 4 -sS -o "$tmp/SHASUMS256.txt" "$base/SHASUMS256.txt"
  ( cd "$tmp" && grep " $name.tar.xz\$" SHASUMS256.txt | sha256sum -c - >/dev/null )
  if [ -w "$prefix" ] || [ "$(id -u)" -eq 0 ]; then mkdir -p "$prefix"; tar -xJf "$tmp/$name.tar.xz" -C "$prefix" --strip-components=1
  else as_root tar -xJf "$tmp/$name.tar.xz" -C "$prefix" --strip-components=1; fi
  rm -rf "$tmp"; export PATH="$prefix/bin:$PATH"
  ok "node $("$prefix/bin/node" --version) installed to $prefix"
}

# ---- 4. whisper.cpp (whisper-cli, used by reel-editor for word-accurate timing) -------------------
install_whisper_cpp() {
  log "whisper.cpp $WHISPER_CPP_TAG"
  local stamp="$CACHE/karlity-studio/whisper-cli.commit"
  if have whisper-cli && [ "$(cat "$stamp" 2>/dev/null)" = "$WHISPER_CPP_COMMIT" ]; then ok "whisper-cli ($WHISPER_CPP_TAG)"; return 0; fi
  local src="$CACHE/karlity-studio/whisper.cpp"
  rm -rf "$src"; mkdir -p "$(dirname "$src")"
  git clone --quiet --depth 1 --branch "$WHISPER_CPP_TAG" "$WHISPER_CPP_REPO" "$src"
  if [ "$(git -C "$src" rev-parse HEAD)" != "$WHISPER_CPP_COMMIT" ]; then
    warn "tag $WHISPER_CPP_TAG no longer points at the pinned commit - not building"; rm -rf "$src"; return 1
  fi
  cmake -S "$src" -B "$src/build" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
        -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_SERVER=OFF >/dev/null
  cmake --build "$src/build" -j"$(nproc)" --target whisper-cli >/dev/null
  mkdir -p "$BIN"; install -m 0755 "$src/build/bin/whisper-cli" "$BIN/whisper-cli"
  echo "$WHISPER_CPP_COMMIT" > "$stamp"; rm -rf "$src"
  ok "whisper-cli built and installed to $BIN"
}

# ---- 5. models -----------------------------------------------------------------------------------
install_models() {
  log "Models"
  if [ "$MODELS" -eq 0 ]; then skip "--no-models given"; return 0; fi
  fetch_verified "$WHISPER_MODEL_URL" "$CACHE/whisper.cpp/$WHISPER_MODEL" "$WHISPER_MODEL_SHA256"
  fetch_verified "$SFACE_URL" "$SKILLS/reel-editor/assets/models/$SFACE_MODEL" "$SFACE_SHA256"
}

# ---- 5b. sound effects of the media-use skill (small, always fetched) ------------------------------
install_sfx() {
  log "Sound effects (media-use)"
  local dir="$SKILLS/media-use/audio/assets/sfx" sha name missing=0
  while read -r sha name; do
    [ -n "$name" ] || continue
    sha_ok "$dir/$name" "$sha" && continue
    missing=1
    mkdir -p "$dir"
    curl -fL --retry 4 --retry-all-errors -sS -o "$dir/$name.part" "$SFX_BASE/$name" || { warn "could not fetch $name"; continue; }
    if sha_ok "$dir/$name.part" "$sha"; then mv "$dir/$name.part" "$dir/$name"; else rm -f "$dir/$name.part"; warn "checksum mismatch: $name"; fi
  done < "$ROOT/scripts/sfx.sha256"
  if [ "$missing" -eq 0 ]; then ok "19 files present (checksums verified)"; else ok "fetched missing files"; fi
}

# ---- 6. Python environments of the skill scripts (uv, from the committed lockfiles) --------------
warm_python() {
  log "Python environments (uv)"
  local s
  for s in watch-video/scripts/watch.py reel-editor/scripts/reel.py reel-editor/scripts/anonymize.py; do
    chmod +x "$SKILLS/$s"
    if uv run --quiet --script "$SKILLS/$s" --help >/dev/null 2>&1; then ok "$s"; else warn "$s could not be prepared"; fi
  done
}

# ---- 6b. studio venv: modules the motion skills import via plain `python3` (pinned, hash-checked) ---
install_venv() {
  log "Python venv for the motion skills"
  local venv="$CACHE/karlity-studio/venv" req="$ROOT/scripts/requirements-motion.txt" want
  want="$(sha256sum "$req" | cut -d' ' -f1)"
  if [ -x "$venv/bin/python" ] && [ "$(cat "$venv/.requirements.sha256" 2>/dev/null)" = "$want" ]; then ok "up to date"; return 0; fi
  uv venv --quiet --allow-existing --python 3.12 "$venv"
  uv pip install --quiet --python "$venv/bin/python" --require-hashes -r "$req"
  echo "$want" > "$venv/.requirements.sha256"; ok "installed into $venv"
}

# ---- 7. Node packages (HyperFrames CLI + GSAP, exact versions from package-lock.json) -------------
install_node_packages() {
  log "Node packages (npm ci)"
  if [ ! -f "$ROOT/package-lock.json" ]; then skip "no package-lock.json"; return 0; fi
  local stamp="$ROOT/node_modules/.lock.sha256" want
  want="$(sha256sum "$ROOT/package-lock.json" | cut -d' ' -f1)"
  if [ "$(cat "$stamp" 2>/dev/null)" = "$want" ]; then ok "node_modules up to date"; return 0; fi
  ( cd "$ROOT" && npm ci --no-audit --no-fund --loglevel=error )
  echo "$want" > "$stamp"; ok "node_modules installed"
}

# ---- 7b. HyperFrames: telemetry off (persisted in ~/.hyperframes/config.json) ----------------------
harden_hyperframes() {
  log "HyperFrames telemetry"
  local hf="$ROOT/node_modules/.bin/hyperframes"
  if [ ! -x "$hf" ]; then skip "CLI not installed"; return 0; fi
  if HYPERFRAMES_NO_TELEMETRY=1 HYPERFRAMES_NO_UPDATE_CHECK=1 "$hf" telemetry disable >/dev/null 2>&1; then ok "disabled"
  else warn "could not disable telemetry; keep HYPERFRAMES_NO_TELEMETRY=1 set"; fi
}

# ---- 8. working folders ----------------------------------------------------------------------------
make_folders() {
  log "Working folders"
  local d
  for d in input output references assets projects styles; do
    mkdir -p "$ROOT/$d"; [ -e "$ROOT/$d/.gitkeep" ] || : > "$ROOT/$d/.gitkeep"
  done
  ok "input output references assets projects styles"
}

# ---- verify ----------------------------------------------------------------------------------------
verify() {
  log "Verification"
  local fail=0
  line() { printf '    %-22s %s\n' "$1" "$2"; }
  need() { if have "$1"; then line "$1" "$2"; else line "$1" "MISSING"; fail=1; fi; }
  need ffmpeg      "$(ffmpeg -version 2>/dev/null | head -n1 | cut -d' ' -f3)"
  need ffprobe     "$(ffprobe -version 2>/dev/null | head -n1 | cut -d' ' -f3)"
  need uv          "$(uv --version 2>/dev/null | cut -d' ' -f2)"
  need node        "$(node --version 2>/dev/null)"
  need npm         "$(npm --version 2>/dev/null)"
  need whisper-cli "$WHISPER_CPP_TAG"
  if have node && ! ver_ge "$(node --version | sed 's/^v//')" "$NODE_MIN"; then line "node" "too old, need >= $NODE_MIN"; fail=1; fi
  if sha_ok "$CACHE/whisper.cpp/$WHISPER_MODEL" "$WHISPER_MODEL_SHA256"; then line "whisper model" "$WHISPER_MODEL"
  else line "whisper model" "MISSING (reel.py transcribe will not run)"; [ "$MODELS" -eq 0 ] || fail=1; fi
  if sha_ok "$SKILLS/reel-editor/assets/models/$SFACE_MODEL" "$SFACE_SHA256"; then line "sface model" "present"
  else line "sface model" "missing (only anonymize.py needs it)"; fi
  if [ -x "$ROOT/node_modules/.bin/hyperframes" ]; then
    line "hyperframes" "$(node -p "require('$ROOT/node_modules/hyperframes/package.json').version" 2>/dev/null)"
  else line "hyperframes" "MISSING (run npm ci)"; fail=1; fi
  if "$CACHE/karlity-studio/venv/bin/python" -c "import numpy, scipy, soundfile, pyloudnorm, cv2, librosa" 2>/dev/null; then line "motion venv" "present"
  else line "motion venv" "MISSING (cinetic audio/QA scripts will not run)"; fail=1; fi
  local n; n="$(find "$SKILLS/media-use/audio/assets/sfx" -name '*.mp3' 2>/dev/null | wc -l)"
  line "media-use sfx" "$n/19 files"
  local browser="${PUPPETEER_EXECUTABLE_PATH:-${CHROME_PATH:-}}"
  if [ -n "$browser" ] && [ -x "$browser" ]; then line "browser" "$browser"
  elif have google-chrome || have chromium || have chromium-browser; then line "browser" "found on PATH"
  else line "browser" "none found (HyperFrames rendering needs Chrome/Chromium)"; fi
  return "$fail"
}

if [ "$CHECK_ONLY" -eq 1 ]; then verify; exit $?; fi

install_system_packages
install_uv
install_node
install_whisper_cpp
install_models
install_sfx
warm_python
install_venv
install_node_packages
harden_hyperframes
make_folders
if verify; then log "Setup complete"; else log "Setup finished with missing pieces (see above)"; exit 1; fi
