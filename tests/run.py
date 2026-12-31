"""Run isolated Luau plugin checks using the real parser fixtures."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# Noctalia draws shell.panel borders only for floating panel surfaces.
for plugin in ("albedo-monitor", "noctaproton-vpn", "forges", "surge", "hypr-displays"):
    manifest = tomllib.loads((ROOT / plugin / "plugin.toml").read_text())
    if plugin == "forges":
        settings = {item["key"]: item for item in manifest["setting"]}
        assert settings["gitlab_url"]["default"] == "https://gitlab.com"
        assert any(
            option["value"] == "gitlab" for option in settings["provider"]["options"]
        )
        assert "glab" in manifest["dependencies"]
        assert manifest["plugin_api"] == 63, (
            "Forges targets plugin API 63 (Noctalia v5.8.0)"
        )
        assert manifest["panel"][0]["height"] == 800, (
            "Forges needs the requested taller workspace"
        )
    panel = manifest["panel"][0]
    assert panel["placement"] == "floating", (
        f"{plugin}: popup must use native floating borders"
    )
    assert panel["position"] == "auto" and panel["open_near_click"] is True
print("Panel placement regression checks passed", flush=True)


def lua_value(value):
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if value is True:
        return "true"
    if value is False:
        return "false"
    if value is None:
        return "nil"
    if isinstance(value, list):
        return "{" + ",".join(lua_value(item) for item in value) + "}"
    if isinstance(value, dict):
        return (
            "{"
            + ",".join(
                "[" + lua_value(key) + "]=" + lua_value(item)
                for key, item in value.items()
            )
            + "}"
        )
    return str(value)


with tempfile.TemporaryDirectory(prefix="noctalia-plugin-tests-") as directory:
    target = Path(directory) / "keybind-cheatsheet"
    shutil.copytree(ROOT / "keybind-cheatsheet", target)
    fixtures = {}
    for path in (target / "tests" / "fixtures").rglob("*"):
        if path.is_file():
            text = path.read_text()
            fixtures["/plugin/tests/" + str(path.relative_to(target / "tests"))] = (
                json.loads(text) if path.suffix == ".json" else text
            )
    fixtures["/plugin/tests/expected.json"] = json.loads(
        (target / "tests/expected.json").read_text()
    )
    fixtures["translations"] = json.loads((target / "translations/en.json").read_text())
    (target / "tests/fixture_data.luau").write_text("return " + lua_value(fixtures))
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(target / "tests/run.luau")],
        check=False,
    )
    if result.returncode:
        sys.exit(result.returncode)
    albedo_test = Path(directory) / "albedo.luau"
    source = (ROOT / "tests/albedo.luau").read_text()
    for marker, filename in (
        ("SERVICE_SOURCE", "service.luau"),
        ("STATUS_SOURCE", "status.luau"),
        ("PANEL_SOURCE", "panel.luau"),
    ):
        source = source.replace(
            "-- " + marker, (ROOT / "albedo-monitor" / filename).read_text()
        )
    albedo_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(albedo_test)], check=False
    )
    if result.returncode:
        sys.exit(result.returncode)
    udiskie_test = Path(directory) / "udiskie.luau"
    source = (ROOT / "tests/udiskie.luau").read_text()
    for marker, filename in (
        ("PANEL_SOURCE", "panel.luau"),
        ("STATUS_SOURCE", "status.luau"),
    ):
        source = source.replace(
            "-- " + marker, (ROOT / "udiskie" / filename).read_text()
        )
    udiskie_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(udiskie_test)], check=False
    )
    if result.returncode:
        sys.exit(result.returncode)
    vpn_test = Path(directory) / "noctaproton.luau"
    source = (ROOT / "tests/noctaproton.luau").read_text()
    for marker, filename in (
        ("PANEL_SOURCE", "panel.luau"),
        ("BAR_SOURCE", "bar.luau"),
        ("SERVICE_SOURCE", "service.luau"),
    ):
        source = source.replace(
            "-- " + marker, (ROOT / "noctaproton-vpn" / filename).read_text()
        )
    vpn_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(vpn_test)], check=False
    )
    if result.returncode:
        sys.exit(result.returncode)
    activity_test = Path(directory) / "forges-activity.luau"
    activity_test.write_text(
        (ROOT / "tests/forges-activity.luau")
        .read_text()
        .replace("-- ACTIVITY_SOURCE", (ROOT / "forges/lib/activity.luau").read_text())
    )
    previous_activity = None
    for timezone in ("UTC", "Europe/Amsterdam", "America/Los_Angeles"):
        result = subprocess.run(
            [sys.argv[1] if len(sys.argv) > 1 else "luau", str(activity_test)],
            env={**os.environ, "TZ": timezone},
            capture_output=True,
            text=True,
            check=False,
        )
        if result.returncode:
            print(result.stderr, file=sys.stderr)
            sys.exit(result.returncode)
        assert previous_activity is None or previous_activity == result.stdout
        previous_activity = result.stdout
    print(
        "Forges activity: Tangled native geometry and UTC boundaries identical in UTC, Amsterdam and Los Angeles",
        flush=True,
    )
    forges_test = Path(directory) / "forges.luau"
    source = (ROOT / "tests/forges.luau").read_text()
    for marker, filename in (
        ("ACTIVITY_SOURCE", "lib/activity.luau"),
        ("GITHUB_SOURCE", "lib/github.luau"),
        ("DATA_SOURCE", "lib/data.luau"),
        ("TANGLED_SOURCE", "lib/tangled.luau"),
        ("GITLAB_SOURCE", "lib/gitlab.luau"),
        ("SERVICE_SOURCE", "service.luau"),
        ("PANEL_SOURCE", "panel.luau"),
        ("WIDGET_SOURCE", "widget.luau"),
    ):
        content = (ROOT / "forges" / filename).read_text()
        if filename in (
            "service.luau",
            "panel.luau",
            "lib/github.luau",
            "lib/tangled.luau",
            "lib/gitlab.luau",
        ):
            for module in ("Activity", "GitHub", "Data", "Tangled", "GitLab"):
                content = content.replace(
                    'require("./lib/' + module.lower() + '.luau")', module
                )
        content = content.replace('require("./activity.luau")', "Activity")
        source = source.replace("-- " + marker, content)
    forges_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(forges_test)], check=False
    )
    if result.returncode:
        sys.exit(result.returncode)
    world_clock_test = Path(directory) / "world-clock.luau"
    source = (ROOT / "tests/world-clock.luau").read_text()
    source = source.replace(
        "-- PANEL_SOURCE", (ROOT / "world-clock/panel.luau").read_text()
    )
    world_clock_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(world_clock_test)],
        check=False,
    )
    if result.returncode:
        sys.exit(result.returncode)
    displays_test = Path(directory) / "hypr-displays.luau"
    source = (ROOT / "tests/hypr-displays.luau").read_text()
    for marker, filename in (
        ("DISPLAYS_SOURCE", "lib/displays.luau"),
        ("SERVICE_SOURCE", "service.luau"),
        ("PANEL_SOURCE", "panel.luau"),
        ("STATUS_SOURCE", "status.luau"),
    ):
        content = (ROOT / "hypr-displays" / filename).read_text()
        content = content.replace(
            'local Displays = require("./lib/displays.luau")\n', ""
        )
        source = source.replace("-- " + marker, content)
    displays_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(displays_test)], check=False
    )
    if result.returncode:
        sys.exit(result.returncode)
    surge_test = Path(directory) / "surge.luau"
    source = (ROOT / "tests/surge.luau").read_text()
    for marker, filename in (
        ("SERVICE_SOURCE", "service.luau"),
        ("STATUS_SOURCE", "status.luau"),
        ("PANEL_SOURCE", "panel.luau"),
    ):
        source = source.replace("-- " + marker, (ROOT / "surge" / filename).read_text())
    surge_test.write_text(source)
    result = subprocess.run(
        [sys.argv[1] if len(sys.argv) > 1 else "luau", str(surge_test)], check=False
    )
    sys.exit(result.returncode)
