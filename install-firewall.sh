#!/usr/bin/env bash
# Redwall — per-application interactive firewall for Hyprland + Caelestia.
# Installs the shell UI (bar shield, allow/deny prompt, rules panel) and wires
# it into your caelestia config, then offers to run the privileged system
# install (nftables + NFQUEUE daemon + systemd service).
#
#   git clone https://github.com/basement-interactive/caelestia-swag
#   cd caelestia-swag && ./install-firewall.sh
#
# Idempotent: re-running updates files in place; wiring patches are applied
# once and touched files are backed up as *.swag-bak.
# Override targets: CAEL=<caelestia config dir> SHELLJSON=<shell.json path>
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo .)

# Piped execution (curl ... | bash): no payload next to the script — fetch it.
if [[ ! -d "$here/firewall" ]]; then
    echo ">> Fetching caelestia-swag"
    tmp=$(mktemp -d)
    git clone --quiet --depth=1 https://github.com/basement-interactive/caelestia-swag "$tmp/caelestia-swag"
    rc=0
    bash "$tmp/caelestia-swag/install-firewall.sh" || rc=$?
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

echo ">> Installing Redwall UI + system files into $CAEL"
(cd "$here/firewall" && find . -type f -print0 | while IFS= read -r -d '' f; do
    install -Dm644 "$f" "$CAEL/${f#./}"
done)
chmod +x "$CAEL"/system/redwall/{redwalld.py,redwall.nft,install.sh,uninstall.sh}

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
    if "modules/firewall" not in s:
        backup(sq)
        s = re.sub(r'(\nimport [^\n]+\n)', r'\1import "modules/firewall"\n', s, count=1)
        if "ConfigToasts {}" in s:
            s = s.replace("ConfigToasts {}", "FirewallPrompt {}\n    FirewallPanel {}\n\n    ConfigToasts {}", 1)
        else:
            s = s.rstrip()[:-1] + "    FirewallPrompt {}\n    FirewallPanel {}\n}\n"
        sq.write_text(s); print("  patched shell.qml")
    else: print("  shell.qml already wired")
else: print("  !! shell.qml missing")

bq = cael/"modules/bar/Bar.qml"
if bq.exists():
    b = bq.read_text()
    if 'roleValue: "firewall"' not in b:
        backup(bq)
        choice = ('            DelegateChoice {\n'
                  '                roleValue: "firewall"\n'
                  '                delegate: EntryWrapper {\n'
                  '                    FirewallButton {\n'
                  '                        objectName: "taskbarFirewall"\n'
                  '                    }\n'
                  '                }\n'
                  '            }\n')
        m = re.search(r'[ \t]*DelegateChoice \{\s*\n\s*roleValue: "tray"', b)
        if m:
            b = b[:m.start()] + choice + b[m.start():]; bq.write_text(b); print("  patched Bar.qml")
        else:
            print('  !! Bar.qml: no tray delegate found - add the "firewall" DelegateChoice by hand')
    else: print("  Bar.qml already wired")
else: print("  !! Bar.qml missing")

try: cfg = json.loads(shelljson.read_text()) if shelljson.exists() else {}
except Exception: cfg = {}
bar = cfg.setdefault("bar", {}); entries = bar.get("entries")
default = ["logo","workspaces","spacer","activeWindow","spacer","tray","clock","statusIcons","power"]
ids = [(e.get("id") if isinstance(e, dict) else e) for e in entries] if entries else list(default)
if "firewall" not in ids:
    ids.insert(ids.index("tray") if "tray" in ids else len(ids), "firewall")
    bar["entries"] = [{"id": i} for i in ids]
    if shelljson.exists(): backup(shelljson)
    shelljson.parent.mkdir(parents=True, exist_ok=True)
    shelljson.write_text(json.dumps(cfg, indent=4)); print("  patched shell.json (bar entries)")
else: print("  shell.json already has firewall entry")
PYEOF

echo
if ask ">> Run the privileged system install now (sudo)? [y/N] "; then
    sudo "$CAEL/system/redwall/install.sh"
else
    echo "   Skipped. The bar shield stays dim until you run:"
    echo "     sudo $CAEL/system/redwall/install.sh"
fi

echo ">> Reloading the shell"
caelestia shell -k >/dev/null 2>&1 || true; sleep 1
caelestia shell -d >/dev/null 2>&1 || true

echo
echo "Done. Red shield appears next to the tray; new outbound apps prompt for a verdict."
echo "Tip (Hyprland): give the fullscreen prompt/panel a fade instead of the default"
echo "layer slide:  layerrule = animation fade, caelestia-firewall-(panel|prompt)"
