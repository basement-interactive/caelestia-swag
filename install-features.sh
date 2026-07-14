#!/usr/bin/env bash
# Features menu — laptop OS-mode hub behind a bar wrench for Hyprland +
# Caelestia. Ships three modes:
#   Maximum performance  50W power plan, pinned clocks, aggressive fans
#   Stay awake           lid close neither suspends nor idles
#   Anti-Heat            curve-optimizer undervolt + early fan curve
# (plus the BedMode backing service the other modes coordinate with).
#
# NOTE: niche by design — the power/fan halves assume an AMD Ryzen laptop
# (ryzenadj) and a ThinkPad fan interface (thinkfan + thinkpad_acpi). The
# menu itself and Stay awake work anywhere.
#
#   git clone https://github.com/basement-interactive/caelestia-swag
#   cd caelestia-swag && ./install-features.sh
#
# Idempotent: re-running updates files in place; wiring patches are applied
# once and touched files are backed up as *.swag-bak.
# Override targets: CAEL=<caelestia config dir> SHELLJSON=<shell.json path>
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo .)

# Piped execution (curl ... | bash): no payload next to the script — fetch it.
if [[ ! -d "$here/features" ]]; then
    echo ">> Fetching caelestia-swag"
    tmp=$(mktemp -d)
    git clone --quiet --depth=1 https://github.com/basement-interactive/caelestia-swag "$tmp/caelestia-swag"
    rc=0
    bash "$tmp/caelestia-swag/install-features.sh" || rc=$?
    rm -rf "$tmp"
    exit $rc
fi

# Prompts must come from the terminal, not the curl pipe.
ask() {
    local a=""
    if [[ -r /dev/tty ]]; then
        read -rp "$1" a < /dev/tty 2>/dev/null || true
    fi
    [[ "${a,,}" == y* ]]
}
CAEL="${CAEL:-$HOME/.config/quickshell/caelestia}"
SHELLJSON="${SHELLJSON:-$HOME/.config/caelestia/shell.json}"

[[ -d "$CAEL" ]] || { echo "Caelestia config not found at $CAEL. Set CAEL=/path and retry." >&2; exit 1; }

# The QML state paths and the root-side units must agree on one absolute
# home; the payload is authored against the maintainer's, personalize it.
echo ">> Installing features UI + system files into $CAEL (personalized for $USER)"
(cd "$here/features" && find . -type f -print0 | while IFS= read -r -d '' f; do
    dst="$CAEL/${f#./}"
    mkdir -p "$(dirname "$dst")"
    sed -e "s|/home/john|$HOME|g" \
        -e "s|-o john -g john|-o $USER -g $USER|g" \
        -e "s|john:john|$USER:$USER|g" "$f" > "$dst"
done)
chmod +x "$CAEL"/system/anti-heat/{anti-heat-apply,anti-heat-sync,install.sh} \
         "$CAEL"/system/max-perf/{max-perf-apply,max-perf-sync,install.sh} \
         "$CAEL"/system/bed-mode/{bed-mode-sync,install.sh}

echo ">> Wiring bar + shell (idempotent; backs up as *.swag-bak)"
python3 - "$CAEL" "$SHELLJSON" <<'PYEOF'
import json, re, sys, pathlib
cael = pathlib.Path(sys.argv[1]); shelljson = pathlib.Path(sys.argv[2])
def backup(p):
    b = p.with_suffix(p.suffix + ".swag-bak")
    if p.exists() and not b.exists(): b.write_bytes(p.read_bytes())

sq = cael/"shell.qml"
if sq.exists():
    s = sq.read_text()
    if "modules/features" not in s:
        backup(sq)
        s = re.sub(r'(\nimport [^\n]+\n)', r'\1import "modules/features"\n', s, count=1)
        if "ConfigToasts {}" in s:
            s = s.replace("ConfigToasts {}", "FeaturesMenu {}\n\n    ConfigToasts {}", 1)
        else:
            s = s.rstrip()[:-1] + "    FeaturesMenu {}\n}\n"
        sq.write_text(s); print("  patched shell.qml")
    else: print("  shell.qml already wired")
else: print("  !! shell.qml missing")

bq = cael/"modules/bar/Bar.qml"
if bq.exists():
    b = bq.read_text()
    if 'roleValue: "features"' not in b:
        backup(bq)
        choice = ('            DelegateChoice {\n'
                  '                roleValue: "features"\n'
                  '                delegate: EntryWrapper {\n'
                  '                    FeaturesButton {\n'
                  '                        objectName: "taskbarFeatures"\n'
                  '                    }\n'
                  '                }\n'
                  '            }\n')
        m = re.search(r'[ \t]*DelegateChoice \{\s*\n\s*roleValue: "tray"', b)
        if m:
            b = b[:m.start()] + choice + b[m.start():]; bq.write_text(b); print("  patched Bar.qml")
        else:
            print('  !! Bar.qml: no tray delegate found - add the "features" DelegateChoice by hand')
    else: print("  Bar.qml already wired")
else: print("  !! Bar.qml missing")

try: cfg = json.loads(shelljson.read_text()) if shelljson.exists() else {}
except Exception: cfg = {}
bar = cfg.setdefault("bar", {}); entries = bar.get("entries")
default = ["logo","workspaces","spacer","activeWindow","spacer","tray","clock","statusIcons","power"]
ids = [(e.get("id") if isinstance(e, dict) else e) for e in entries] if entries else list(default)
if "features" not in ids:
    anchor = "firewall" if "firewall" in ids else "tray"
    ids.insert(ids.index(anchor) if anchor in ids else len(ids), "features")
    bar["entries"] = [{"id": i} for i in ids]
    if shelljson.exists(): backup(shelljson)
    shelljson.parent.mkdir(parents=True, exist_ok=True)
    shelljson.write_text(json.dumps(cfg, indent=4)); print("  patched shell.json (bar entries)")
else: print("  shell.json already has features entry")
PYEOF

echo
echo ">> Root halves (each needs sudo; all skippable — the menu shows"
echo "   'Root half missing' on rows whose system side is not installed):"
for mode in anti-heat max-perf bed-mode; do
    if ask "   Install $mode system half now? [y/N] "; then
        sudo "$CAEL/system/$mode/install.sh"
    else
        echo "   Skipped: sudo $CAEL/system/$mode/install.sh"
    fi
done

echo ">> Reloading the shell"
caelestia shell -k >/dev/null 2>&1 || true; sleep 1
caelestia shell -d >/dev/null 2>&1 || true

echo
echo "Done. Wrench icon appears next to the tray; modes persist across reboots."
echo "IPC: caelestia shell features status|toggleMenu|toggleMaxPerf|toggleAntiHeat|toggleLidStay"
echo "Tip (Hyprland): give the fullscreen menu a fade instead of the default layer"
echo "slide:  layerrule = animation fade, caelestia-features-menu"
