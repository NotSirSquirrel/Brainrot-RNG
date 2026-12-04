#!/bin/bash
# Double-click this file (macOS) to:
#   1. get the latest game code from GitHub
#   2. make sure Rojo is installed
#   3. open Roblox Studio and start Rojo, ready for you to click Connect
# Leave the Terminal window open while you work. Close it to stop Rojo.

BRANCH="claude/friendly-brahmagupta-6j92jb"
PORT=34872

cd "$(dirname "$0")" || exit 1
export PATH="$HOME/.rokit/bin:$HOME/.aftman/bin:$PATH"

say_step() { printf '\n\033[1;36m==> %s\033[0m\n' "$1"; }
fail() {
	printf '\n\033[1;31m%s\033[0m\n' "$1"
	read -r -p "Press Enter to close this window."
	exit 1
}

say_step "Getting the latest code"
git checkout -q "$BRANCH" 2>/dev/null || fail "Couldn't switch to the game branch. Close Studio's open scripts and try again."
if ! git pull --ff-only -q origin "$BRANCH"; then
	fail "Couldn't update. If you changed files yourself, they block the update. Ask Claude for help and paste this window's text."
fi
echo "Up to date: $(git log -1 --format='%s')"

say_step "Checking Rojo is installed"
if ! command -v rokit >/dev/null 2>&1; then
	fail "Rokit isn't installed yet. Follow step 1 of 'Live sync with Rojo' in README.md, then try again."
fi
rokit install >/dev/null 2>&1
command -v rojo >/dev/null 2>&1 || fail "Rojo didn't install. Run 'rokit install' in Terminal and check the error."

# Stop a Rojo left running from last time, so the port is free.
OLD=$(lsof -ti tcp:"$PORT" 2>/dev/null)
if [ -n "$OLD" ]; then
	say_step "Stopping the old Rojo"
	kill $OLD 2>/dev/null
	sleep 1
fi

say_step "Opening Roblox Studio"
open -a "RobloxStudio" 2>/dev/null || echo "(Couldn't find Roblox Studio. Open it yourself.)"

printf '\n\033[1;32mLast step, in Studio:\033[0m\n'
echo "  1. Open your Brainrot RNG place (or a new Baseplate)."
echo "  2. Click the Plugins tab, then Rojo, then Connect."
echo "  3. Press Play."
echo
echo "Keep this window open. Close it when you're done."

say_step "Starting Rojo"
exec rojo serve
