# Hyprland Displays

Change Hyprland outputs on the fly without editing the config: resolution,
scale, rotation, flip, position, on/off, and mirroring. Changes are runtime
monitor rules (`hyprctl eval 'hl.monitor({ ... })'`), so they last until
Hyprland reloads its config. **Restore** in the panel reloads it on demand.

Requires Noctalia v5.8.0 (API 63) and Hyprland 0.56 or later with a Lua
config.

## Setup

Enable `adam0/hypr-displays` and add `adam0/hypr-displays:status` to a bar, or
open the panel directly:

```sh
noctalia msg panel-toggle adam0/hypr-displays:panel
```

## Panel

A scaled sketch shows the layout, including unapplied edits. Click an output
to open its settings below; only one output is expanded at a time, so the
panel never scrolls. Outputs that take no layout space (switched off or
mirroring) appear as buttons under the sketch. The settings are an on/off
switch, mirror source, resolution, scale, rotation and flip, and a position
picker (left of, right of, above or below another output) with exact X/Y
fields. Edits stay local until **Apply**; a second **Apply** during a
countdown reverts together with the first.
The panel blocks layouts that overlap, switch off the last usable output,
mirror a mirror, or use a mode the output does not report.

After **Apply**, a banner asks to keep the change. Without **Keep**, it
reverts after the configured confirmation time (15 seconds by default; 0
disables the prompt). The bar icon shows the countdown and turns to the
primary colour while any output differs from the config. If Noctalia exits
during a countdown, the previous layout is restored.

Cards and the sketch follow the shell's corner radius scale and panel border
settings.

## IPC

```sh
S=adam0/hypr-displays:service
noctalia msg plugin $S all mirror "HDMI-A-1 eDP-1"   # HDMI-A-1 shows eDP-1
noctalia msg plugin $S all unmirror HDMI-A-1
noctalia msg plugin $S all set "DP-1 scale=1.5 transform=1 x=1920 y=0"
noctalia msg plugin $S all keep      # or revert
noctalia msg plugin $S all restore   # hyprctl reload
noctalia msg plugin $S all refresh
```

`set` accepts `mode`, `scale`, `transform` (0–7), `x`, `y`, `mirror` and
`disabled`; other fields keep their live values. IPC changes use the same
validation and confirmation as the panel.

## Notes

Hyprland merges a runtime rule into the existing rule for the same output
name. The plugin also passes the current bit depth and colour-management
preset explicitly. Config rules matched by `desc:` are separate rules, so their
other options (VRR, ICC, SDR/HDR tuning) may not carry over while a runtime
rule is active.

The panel layout and keep/revert flow are modelled on
[Hyprland Settings](https://github.com/noctalia-dev/community-plugins/tree/main/hyprland-settings)'s
Displays page, and mirroring on
[Hypr-Screen-Mirror](https://github.com/noctalia-dev/community-plugins/tree/main/hypr-screen-mirror).
Neither writes runtime-only rules; this plugin never touches config files.
