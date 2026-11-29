#!/usr/bin/env python3
"""Build a platform-specific Lightroom plug-in release with a bundled helper."""
import platform
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parent
PLUGIN_SOURCE = ROOT / "NegativeToPositive.lrplugin"
HELPER_NAME = "NegativeToPositiveHelper"
BUILD_ROOT = ROOT / "build" / "release"
DIST_ROOT = ROOT / "dist"


def get_platform_tag():
    system = platform.system()
    machine = platform.machine().lower()
    if system == "Windows" and machine in {"amd64", "x86_64"}:
        return "Windows-x86_64", True
    if system == "Darwin" and machine in {"arm64", "aarch64"}:
        return "macOS-arm64", False
    if system == "Darwin" and machine in {"x86_64", "amd64"}:
        return "macOS-x86_64", False
    raise SystemExit(
        "Builds are supported on Windows x86_64 and macOS arm64/x86_64. "
        "Run this script on the target platform."
    )


def main():
    tag, hide_console = get_platform_tag()
    helper_dist = BUILD_ROOT / "pyinstaller-dist"
    helper_work = BUILD_ROOT / "pyinstaller-work"
    helper_spec = BUILD_ROOT / "pyinstaller-spec"
    package_root = DIST_ROOT / "package"
    release_root = package_root / "NegativeToPositive"
    output_zip = DIST_ROOT / f"LRNegativeToPositive-{tag}.zip"

    for path in (helper_dist, helper_work, helper_spec, package_root):
        shutil.rmtree(path, ignore_errors=True)
    helper_dist.mkdir(parents=True)
    DIST_ROOT.mkdir(parents=True, exist_ok=True)

    command = [
        sys.executable,
        "-m",
        "PyInstaller",
        "--noconfirm",
        "--clean",
        "--onedir",
        "--name",
        HELPER_NAME,
        "--distpath",
        str(helper_dist),
        "--workpath",
        str(helper_work),
        "--specpath",
        str(helper_spec),
    ]
    if hide_console:
        command.append("--noconsole")
    command.append(str(PLUGIN_SOURCE / "helper_cli.py"))
    subprocess.run(command, cwd=ROOT, check=True)

    release_root.mkdir(parents=True)
    shutil.copy2(ROOT / "README.md", release_root / "README.md")
    shutil.copy2(ROOT / "LICENSE", release_root / "LICENSE")
    plugin_target = release_root / PLUGIN_SOURCE.name
    shutil.copytree(PLUGIN_SOURCE, plugin_target)
    (plugin_target / "Helpers").mkdir()
    shutil.copytree(
        helper_dist / HELPER_NAME,
        plugin_target / "Helpers" / HELPER_NAME,
    )

    output_zip.parent.mkdir(parents=True, exist_ok=True)
    output_zip.unlink(missing_ok=True)
    with zipfile.ZipFile(output_zip, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for path in release_root.rglob("*"):
            if path.is_file():
                archive.write(path, path.relative_to(package_root))

    print(f"Release package created: {output_zip}")


if __name__ == "__main__":
    main()
