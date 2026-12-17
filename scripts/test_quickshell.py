#!/usr/bin/env python3
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT / "home/.chezmoiscripts"
QML = ROOT / "home/dot_config/quickshell"
I3 = ROOT / "home/dot_local/bin/displayctl.d/i3.sh"


def run(command, **kwargs):
    return subprocess.run(command, text=True, capture_output=True, check=True, **kwargs).stdout


def render(path, **flags):
    data = dict(is_arch=False, is_debian=False, is_ubuntu=False, has_i3=False,
                has_hyprland=False, hyprland_supported=True)
    data.update(flags)
    values = " ".join(f'"{key}" {str(value).lower()}' for key, value in data.items())
    return run(["chezmoi", "--config", "/dev/null", "--config-format", "toml", "execute-template"],
               input="{{ with dict " + values + " }}" + path.read_text() + "{{ end }}")


def installed_packages(script):
    return run(["bash"], input="""
sudo() { printf '%s\\n' "$*"; }
pacman() { return 0; }
curl() { :; }
gpg() { cat >/dev/null; }
id() { printf 'video\\n'; }
""" + script).split()


def edid(serial=""):
    data = bytearray(128)
    data[8:10] = bytes([0x10, 0xac])
    data[54:72] = bytes([0, 0, 0, 0xfc, 0]) + b"DELL U2412M\n  "
    if serial:
        data[72:90] = bytes([0, 0, 0, 0xff, 0]) + (serial + "\n").ljust(13).encode()
    return data.hex()


class QuickshellRegression(unittest.TestCase):
    def test_arch_installs_quickshell_only_for_desktops(self):
        for i3, hyprland in [(False, False), (True, False), (False, True), (True, True)]:
            with self.subTest(i3=i3, hyprland=hyprland):
                packages = installed_packages(render(
                    SCRIPTS / "run_onchange_install-arch-packages.sh.tmpl",
                    is_arch=True, has_i3=i3, has_hyprland=hyprland))
                self.assertEqual("quickshell" in packages, i3 or hyprland)

    def test_i3_installs_widget_dependencies_on_debian_and_ubuntu(self):
        for ubuntu in [False, True]:
            with self.subTest(ubuntu=ubuntu):
                packages = installed_packages(render(
                    SCRIPTS / "run_onchange_before_install-desktop-packages.sh.tmpl",
                    is_debian=True, is_ubuntu=ubuntu, has_i3=True,
                    hyprland_supported=not ubuntu))
                self.assertTrue({"bluez", "upower", "fastfetch"} <= set(packages), packages)

    def test_qt_upgrade_reaches_rebuild_guard_on_next_apply(self):
        installer, = SCRIPTS.glob("*before_install-quickshell.sh.tmpl")
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            scripts = tmp / "source/.chezmoiscripts"
            scripts.mkdir(parents=True)
            (scripts / installer.stem).write_text(render(
                installer, is_debian=True, is_ubuntu=True, has_i3=True,
                hyprland_supported=False))
            hooks = tmp / "bash-env"
            hooks.write_text("""
quickshell() { :; }
qtpaths6() { printf '%s\\n' "$QT_VERSION"; }
sudo() { printf 'BUILD_REQUIRED\\n'; exit 29; }
""")
            stamp = tmp / "stamp"
            stamp.write_text("v0.3.2 6.10.0\n")
            config = tmp / "config.toml"
            config.write_text("")
            command = ["chezmoi", "--config", str(config), "--source", str(tmp / "source"),
                       "--destination", str(tmp / "target"), "--persistent-state",
                       str(tmp / "state.boltdb"), "apply", "--include", "scripts"]
            env = dict(os.environ, BASH_ENV=str(hooks), QS_STAMP=str(stamp), QT_VERSION="6.10.0")
            run(command, env=env)
            env["QT_VERSION"] = "6.10.1"
            changed = subprocess.run(command, env=env, text=True, capture_output=True)
            self.assertIn("BUILD_REQUIRED", changed.stdout)
            self.assertNotEqual(changed.returncode, 0)

    def test_monitor_ids_stay_unique_and_match_saved_profiles(self):
        for serials in [("", ""), ("one", "two"), ("one",)]:
            with self.subTest(serials=serials), tempfile.TemporaryDirectory() as tmp:
                tmp = Path(tmp)
                profile = tmp / "autorandr/test"
                profile.mkdir(parents=True)
                records, setup = "", ""
                for i, serial in enumerate(serials, 1):
                    output = f"DP-{i}"
                    records += (f"OUT {output} 0 1920x1200+{(i-1)*1920}+0 normal\n"
                                f"EDID {edid(serial)}\nMODE 1920 1200 60 1 1\nEND\n")
                    setup += f"{output} {edid(serial)}\n"
                (profile / "setup").write_text(setup)
                live = json.loads(run(
                    ["bash", "-c", 'source "$1"; i3_records_to_json', "bash", str(I3)],
                    input=records))
                ids = [m["id"] for m in live["monitors"]]
                self.assertEqual(len(set(ids)), len(serials), ids)
                self.assertEqual([m["output"] for m in live["monitors"]],
                                 [f"DP-{i}" for i in range(1, len(serials) + 1)])
                saved = run(["bash", "-c",
                             'source "$1"; AUTORANDR_DIR="$2"; be_layout_ids test',
                             "bash", str(I3), str(tmp / "autorandr")]).splitlines()
                self.assertEqual(ids, saved)
                if serials == ("", ""):
                    self.assertEqual(ids, ["DEL DELL U2412M @DP-1", "DEL DELL U2412M @DP-2"])
                else:
                    self.assertEqual(ids, [f"DEL DELL U2412M {s}" for s in serials])

    def test_workspace_name_is_one_escaped_i3_argument(self):
        source = (QML / "Wm.qml").read_text()
        function = re.search(r"  function goToWorkspace.*?\n  }", source, re.S)[0]
        function = function.replace("key: string", "key").replace("): void", ")")
        for key in ["1", "1: code, docs; nop", '2: "quotes" \\ path']:
            with self.subTest(key=key):
                command = json.loads(run(["node", "-e", """
const vm = require("node:vm");
const context = {isHyprland: false, Quickshell: {execDetached: args => context.args = args}};
vm.createContext(context);
vm.runInContext(process.argv[1], context);
context.goToWorkspace(process.argv[2]);
console.log(JSON.stringify(context.args));
""", function, key]))
                quoted = '"' + key.replace("\\", "\\\\").replace('"', '\\"') + '"'
                self.assertEqual(command, ["i3-msg", "workspace " + quoted])

    def test_i3_grab_closes_after_unpinning_focused_popup(self):
        source = (QML / "FocusGrab.qml").read_text()
        active = re.search(r"  onActiveChanged: ([^\n]+)", source)[1]
        focused = re.search(r"  onFocusedChanged: \{(.*?)\n  }", source, re.S)[1]
        results = json.loads(run(["node", "-e", """
const vm = require("node:vm");
const results = [];
for (const [hyprland, focused] of [[false, true], [false, false], [true, true]]) {
  let cleared = 0;
  const context = {active: true, focused, hadFocus: false,
                   Wm: {isHyprland: hyprland}, cleared: () => cleared++};
  vm.createContext(context);
  vm.runInContext(process.argv[1], context);
  context.focused = false;
  vm.runInContext("(function() {" + process.argv[2] + "})()", context);
  results.push(cleared);
}
console.log(JSON.stringify(results));
""", active, focused]))
        self.assertEqual(results, [1, 0, 0])


if __name__ == "__main__":
    unittest.main()
