# Karlity Video Studio - shell environment for the skill scripts. Source it, do not execute it:
#
#   source scripts/studio-env.sh && <command>
#
# It puts the studio's Python venv (numpy, scipy, soundfile, opencv, librosa, ...) first on PATH so
# the motion skills' `python3` calls find their modules, exposes the pinned HyperFrames CLI, points
# Remotion/HyperFrames at the Chrome that is already installed, and keeps telemetry switched off.
_studio_root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
_studio_venv="${XDG_CACHE_HOME:-$HOME/.cache}/karlity-studio/venv"

[ -d "$_studio_venv/bin" ] && case ":$PATH:" in *":$_studio_venv/bin:"*) ;; *) PATH="$_studio_venv/bin:$PATH" ;; esac
[ -d "$_studio_root/node_modules/.bin" ] && case ":$PATH:" in *":$_studio_root/node_modules/.bin:"*) ;; *) PATH="$PATH:$_studio_root/node_modules/.bin" ;; esac
export PATH

export STUDIO_ROOT="$_studio_root"
export HYPERFRAMES_NO_TELEMETRY=1 DO_NOT_TRACK=1 HYPERFRAMES_SKIP_SKILLS=1 HYPERFRAMES_NO_UPDATE_CHECK=1
export HYPERFRAMES_STANDALONE_CLI_VERSION="${HYPERFRAMES_STANDALONE_CLI_VERSION:-0.10.43}"

# Browser for rendering: reuse an installed Chrome/Chromium instead of letting the tools download one.
if [ -z "${HYPERFRAMES_BROWSER_PATH:-}" ]; then
  for _b in "${CHROME_PATH:-}" "${PUPPETEER_EXECUTABLE_PATH:-}" /usr/bin/google-chrome /usr/bin/chromium /usr/bin/chromium-browser; do
    if [ -n "$_b" ] && [ -x "$_b" ]; then export HYPERFRAMES_BROWSER_PATH="$_b"; break; fi
  done
fi
if [ -z "${REMOTION_BROWSER:-}" ]; then
  for _b in "${PLAYWRIGHT_BROWSERS_PATH:-/opt/pw-browsers}"/chromium_headless_shell-*/chrome-headless-shell-linux64/chrome-headless-shell \
            "${PLAYWRIGHT_BROWSERS_PATH:-/opt/pw-browsers}"/chromium_headless_shell-*/chrome-linux/headless_shell; do
    if [ -x "$_b" ]; then export REMOTION_BROWSER="$_b" CHROMIUM_PATH="$_b"; break; fi
  done
fi
unset _studio_root _studio_venv _b
