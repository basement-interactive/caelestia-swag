# caelestia-swag

Add-ons for [Caelestia](https://github.com/caelestia-dots/shell) on Hyprland.
Two independent installs — take what you want:

| | What | Install |
|---|---|---|
| **Redwall** | Per-app interactive outbound firewall: first connection is held at the kernel (NFQUEUE) while a bar prompt asks allow/deny; verdicts are remembered per-executable. Bar shield + rules panel UI. | `./install-firewall.sh` |
| **Features menu** | Laptop OS-mode hub behind a bar wrench: Maximum performance, Stay awake on lid close, Anti-Heat (curve-optimizer undervolt + early fans). Niche — power/fan halves assume an AMD Ryzen ThinkPad (ryzenadj + thinkfan); menu + Stay awake work anywhere. | `./install-features.sh` |

One command each:

```sh
curl -fsSL https://raw.githubusercontent.com/basement-interactive/caelestia-swag/main/install-firewall.sh | bash
curl -fsSL https://raw.githubusercontent.com/basement-interactive/caelestia-swag/main/install-features.sh | bash
```

Or from a clone:

```sh
git clone https://github.com/basement-interactive/caelestia-swag
cd caelestia-swag
./install-firewall.sh    # and/or
./install-features.sh
```

Both installers are idempotent: files are copied into
`~/.config/quickshell/caelestia` (override with `CAEL=`), the bar/shell/
`shell.json` wiring is patched once (touched files backed up as
`*.swag-bak`), and each privileged system half is an optional prompted
`sudo` step you can skip and run later.

## Layout

```
firewall/            everything install-firewall.sh copies (UI + system/redwall)
features/            everything install-features.sh copies (UI + system/{anti-heat,max-perf,bed-mode})
install-firewall.sh
install-features.sh
```

Per-component docs: `firewall/system/redwall/README.md`,
`features/system/*/README.md`.

## Requirements

- Caelestia shell (quickshell) on Hyprland
- Firewall: `nftables`, `libnetfilter_queue`, python3 + gcc (venv build)
- Features: `ryzenadj` (+ `ryzen_smu` kernel module on strict-devmem kernels
  such as CachyOS), `thinkfan`, `power-profiles-daemon`, ThinkPad
  (`thinkpad_acpi fan_control=1` — bed-mode's install writes the modprobe conf)

## Hyprland niceties

Fullscreen scrim layers inherit the global layer *slide* animation; fade looks
much better:

```
layerrule = animation fade, caelestia-(features-menu|firewall-(panel|prompt))
```
