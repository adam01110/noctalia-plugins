# Compatibility and upstream review

These forks target Noctalia **v5.8.0**, plugin API **63**, the newest level
that release supports. All manifests require API 63; older shells must use an
earlier repository revision. API levels are cumulative minimum requirements.
API 43 retired the `surface_variant` and `outline` palette roles; these
plugins use `surface_container` and `outline_variant` instead (the
`on_surface_variant` role and the `outline` button variant are unchanged).
No other level from 35 to 63 requires a source migration; API 57's key-repeat
`onKey` behaviour affects only panels with `capture_keys`, which none of these use.

References:

- [API compatibility table](https://docs.noctalia.dev/noctalia/plugins/development/plugin-api/)
- [Noctalia v5.8.0](https://github.com/noctalia-dev/noctalia/releases/tag/v5.8.0)
- [Reviewed community snapshot](https://github.com/noctalia-dev/community-plugins/tree/2aa247e8fcfee57e520048e02eca3e33dfebfe67)
- [Reviewed official snapshot](https://github.com/noctalia-dev/official-plugins/tree/21e572e96396b032b1c493f3686e5c68672d4f83)

## Custom plugin

**Albedo Monitor** (`adam0/albedo-monitor`) is an original API-63 plugin inspired
by Bloom’s session and usage indicator. It uses an albedo-suite helper and the
Albedo daemon, not Bloom’s code or Claude Code hooks. The shell owns the outer
popup outline; the panel defaults to floating placement so that outline is
visible. Session/account cards retain configured outlines. Header buttons
use native default surfaces, matching Color Picker. Secondary and bar text use
a 12px base; section and card headings use 14px, before native accessibility
scaling.

**Hyprland Displays** (`adam0/hypr-displays`) is an original API-63 plugin. Its
per-output cards and keep/revert countdown follow the Displays page of
michael-retunzew's Hyprland Settings 1.0.1 (MIT), and its mirroring follows
profidev's Hypr-Screen-Mirror 0.1.0 (MIT), both in the
[reviewed community snapshot](https://github.com/noctalia-dev/community-plugins).
No code is copied: it applies runtime `hl.monitor` rules through
`hyprctl eval` instead of writing config files, and uses
`noctalia.compositor.subscribe` rather than `socat`. Cards use the shell's
radius scale and panel border settings like the other custom plugins.

## Fork changes

- **Forges:** adapted Shangshui0302's GitHub Kanban 0.2.6 from
  [`63150dc53560297140164083b4d14d4aaaf59bc8`](https://github.com/noctalia-dev/community-plugins/tree/63150dc53560297140164083b4d14d4aaaf59bc8/github-kanban)
  as `adam0/forges`, targeting API 63 rather than upstream API 43. Tangled via
  `tg` is the startup default, with a session provider switch and shared
  repository/PR/issue lists, plus native monthly activity. GitHub also has a
  paged read/all/unread inbox. Per-provider/resource caches avoid unrelated
  refetches on navigation. Custom radii and
  outlines follow shell settings, and the panel defaults to floating near-click
  placement. See [Forges setup and scope](forges/SETUP.md) for retained features
  and intentional differences. Upstream declares MIT but supplies no separate
  license file in this snapshot. The native six-month activity model is adapted
  from Tangled's `ProfileActivityChart.svelte` / `profileActivityChart.ts` at
  [`6598d2fc5d76dbdee20fae59801b6b35973d8836`](https://tangled.org/tangled.org/core/tree/6598d2fc5d76dbdee20fae59801b6b35973d8836/web/src/lib/components/profile).
  The original MIT notice is retained in `forges/TANGLED-LICENSE`. The Luau adaptation
  preserves Tangled's layout with transparent native graph layers beneath a
  six-column native label/glyph table;
  it imports neither SVG images nor Svelte/web scaffolding. Upstream 0.2.7's
  dashboard refresh guards target the Following feed, avatars and dashboard
  cache that Forges does not retain; Forges already discards replies from
  invalidated accounts through per-provider epochs and identity checks.
- **Keybind Cheatsheet:** synchronized the upstream 0.3.2 parser and panel,
  including staged parsing and progressive rendering to stay within callback
  CPU budgets, Fcitx5 hotkeys, sequential-binding grouping, modifier labels,
  keyboard names, and fixture files. Retained the local five-column cap.
  Also invalidate cached rows when settings change, so modifier labels update.
  Synchronized upstream 0.3.5's parser fixes: number-row and keypad keycode
  binds are named, and Niri shows only the bind it uses for a key bound more
  than once.
- **Nix Monitor:** retained the local 2.0 generation/store-only fork. Upstream
  1.3.1's nixpkgs branch polling and update controls are intentionally excluded;
  restoring them would undo the local scope reduction. Upstream entry names
  `nix_monitor.luau` and `nix_monitor_service.luau` map to local `widget.luau`
  and `service.luau`. Upstream 1.3.3 only adds NixOS 26.11 branch options for
  that excluded polling, so nothing was imported.
- **Udiskie Manager:** uses the distinct `adam0/udiskie` ID, including its panel
  and service IPC targets. The panel retains local corner-radius scaling and
  uses native default button surfaces for Settings. Includes upstream 0.1.2's
  fix that shows Eject and Power off only for ejectable or detachable drives.
- **NoctaProton VPN:** forked community 1.0.1 as `adam0/noctaproton-vpn`.
  Custom surfaces scale their radii with `shell.corner_radius_scale`, including
  square corners. Floating placement enables Noctalia’s outer popup outline;
  card outlines use `shell.panel.borders`, `border_width`, and `border_color`.
  Buttons use native surface styling rather than transparent outlined variants.
  Already includes upstream 1.0.2's Proton-only WireGuard detection.
  Synchronized upstream 1.0.3: `servers.py` reads Proton's `ExitLocation`
  coordinates, the server cache is refreshed when older than 15 minutes,
  country loads use the best city, settings come from `settings.json`, `info`
  and `status` run separately, unchanged state is not republished, the panel
  sends `panel-open`, and right-clicking the shortcut opens the panel. The local
  NetworkManager event monitor replaces upstream's sysfs tunnel polling, so
  there is no `refresh_interval` setting; while connected, `info` runs every 30
  minutes, and after a terminal sign-in starts it is checked every 30 seconds
  for up to 10 minutes.
- **World Clock:** imported official 1.2.1 from
  [`e1eac19947d4dbb7adb5a22c1de41ec348c4ca3d`](https://github.com/noctalia-dev/official-plugins/tree/e1eac19947d4dbb7adb5a22c1de41ec348c4ca3d/world_clock)
  as 1.2.2, then synchronized official 1.3.0's plan mode (day/half-hour
  picker with working-hours highlighting) as 1.3.1. Retains the `noctalia/world_clock` ID and Noctalia
  attribution so existing settings and persisted zones remain compatible.
  Upstream declares MIT in its manifest; that snapshot ships no separate license
  file. Only runtime files and the English translation are imported. Zone cards
  and drop targets follow the shell corner-radius scale, cards have outlines,
  and the Add button and input share the native `md` control-height tier.

## Checks

```sh
noctalia plugins lint .
python3 tests/run.py /path/to/luau
nix fmt
nix flake check --no-update-lock-file
```

The isolated Luau tests cover the five upstream parser fixture cases, a
180-binding staged Niri refresh, last-good recovery after a failed refresh,
progressive panel opening/closing, and keyboard names.
Albedo checks cover the poller, literal command arguments, active/waiting
subagents, quota windows, stale data, failure recovery, and bounded panel lists.
World Clock checks cover card outlines, radius settings, matched control heights,
and zone commands. They do not exercise compositor surfaces or real
device/rebuild actions.
