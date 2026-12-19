<!-- rumdl-disable MD033 MD041 -->

<div align="center">

# noctalia-plugins

Customized [Noctalia](https://github.com/noctalia-dev/noctalia) plugins used
by my system configuration.

[![Repo Size](https://img.shields.io/github/repo-size/adam01110/noctalia-plugins?style=flat-square&labelColor=504945&label=repo%20size&color=3c3836)](https://github.com/adam01110/noctalia-plugins)
<br />
[![Nix](https://img.shields.io/badge/Nix-flakes-8ec07c?style=flat-square&labelColor=504945&logo=nixos&logoColor=ebdbb2)](https://nixos.wiki/wiki/Flakes)
[![Noctalia](https://img.shields.io/badge/Noctalia-plugins-83a598?style=flat-square&labelColor=504945)](https://github.com/noctalia-dev/noctalia)

[Plugins](#plugins) - [Usage](#usage) - [Dependencies](#dependencies) - [Development](#development)

</div>

<!-- rumdl-enable MD033 MD041 -->

This collection contains community Noctalia plugin forks, custom Albedo
and Surge monitors, and a Hyprland display manager.

## Plugins

| Plugin | ID | Origin |
| --- | --- | --- |
| [Albedo Monitor](./albedo-monitor) | `adam0/albedo-monitor` | Custom plugin, inspired by [Bloom](https://noctalia.dev/plugins/community/bloom) |
| [Forges](./forges/SETUP.md) | `adam0/forges` | Tangled/GitHub redesign of [GitHub Kanban](https://github.com/noctalia-dev/community-plugins/tree/main/github-kanban) |
| [Hyprland Displays](./hypr-displays) | `adam0/hypr-displays` | Custom plugin, modelled on [Hyprland Settings](https://github.com/noctalia-dev/community-plugins/tree/main/hyprland-settings) and [Hypr-Screen-Mirror](https://github.com/noctalia-dev/community-plugins/tree/main/hypr-screen-mirror) |
| [Keybind Cheatsheet](./keybind-cheatsheet) | `kenn/keybind-cheatsheet` | [Community plugin](https://github.com/noctalia-dev/community-plugins/tree/main/keybind-cheatsheet) |
| [Nix Monitor](./nix-monitor) | `avivbintangaringga/nix-monitor` | [community plugin](https://github.com/noctalia-dev/community-plugins/tree/main/nix-monitor) |
| [NoctaProton VPN](./noctaproton-vpn) | `adam0/noctaproton-vpn` | [Community plugin](https://github.com/noctalia-dev/community-plugins/tree/main/noctaproton-vpn) |
| [Surge](./surge) | `adam0/surge` | Custom plugin for [Surge](https://github.com/SurgeDM/Surge) downloads |
| [Udiskie Manager](./udiskie) | `adam0/udiskie` | [Community plugin](https://github.com/noctalia-dev/community-plugins/tree/main/udiskie) |
| [World Clock](./world-clock) | `noctalia/world_clock` | [Official plugin](https://github.com/noctalia-dev/official-plugins/tree/main/world_clock) |

Forks retain upstream author identities. Udiskie Manager uses `adam0/udiskie`
to distinguish it from the community copy. Albedo Monitor uses its own ID and
reads Albedo directly rather than Claude Code hooks.

## Usage

### Nix flake

Add the repository as a flake input:

```nix
{
  inputs.noctalia-plugins.url = "path:/absolute/path/to/noctalia-plugins";
}
```

Use `inputs.noctalia-plugins.lib.source` wherever the configuration expects the
plugin source path.

### Noctalia path source

Clone the repository, then add its root directly as a local Noctalia path source:

```bash
noctalia msg plugins source add local path /absolute/path/to/noctalia-plugins
```

The plugins can then be enabled and configured through Noctalia's plugin settings.

Surge hides only its download count and meter when idle; its launcher stays
visible. See its
[setup instructions](./surge/README.md) for the server address and widget ID.

## Dependencies

Noctalia resolves each plugin's declared command dependencies. The main
external tools are:

| Plugin | Commands |
| --- | --- |
| Albedo Monitor | `albedo-monitor` from albedo-suite, `timeout` |
| Forges | `tg`, `gh`, `xdg-open` |
| Hyprland Displays | `hyprctl` (Hyprland 0.56+ Lua config) |
| Keybind Cheatsheet | `hyprctl` |
| Nix Monitor | `nix`, `nix-store`, `nixos-rebuild`, plus standard shell utilities |
| Surge | `surge` v0.12.2 or later, `timeout` |
| Udiskie Manager | `udiskie`, `udisks2`, `xdg-open` |

## Development

From the repository root:

```bash
# Format every supported file
nix fmt

# Run flake and formatter checks
nix flake check
```
