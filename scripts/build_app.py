#!/usr/bin/env python3
"""Build the FuJian (浮笺) macOS app bundle."""
import argparse
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run(args, *, cwd=ROOT):
    subprocess.run([str(arg) for arg in args], cwd=cwd, check=True)


def capture(args, *, cwd=ROOT):
    return subprocess.check_output([str(arg) for arg in args], cwd=cwd, text=True).strip()


def signing_arguments(identity):
    if identity == "-":
        return ["--sign", "-", "--timestamp=none"]
    return ["--sign", identity, "--options", "runtime", "--timestamp"]


def verify_universal(binary):
    architectures = set(capture(["lipo", "-archs", binary]).split())
    if not {"arm64", "x86_64"}.issubset(architectures):
        raise RuntimeError(f"{binary.name} is not a universal arm64/x86_64 binary: {architectures}")


def populate_bundle(app, binaries, resources, commit, dirty):
    macos = app / "Contents/MacOS"
    target_resources = app / "Contents/Resources"
    macos.mkdir(parents=True)
    target_resources.mkdir()
    for executable in ["FuJian", "fujian-cli"]:
        shutil.copy2(binaries / executable, macos / executable)
    icon_file = resources / "AppIcon.icns"
    if icon_file.exists():
        shutil.copy2(icon_file, target_resources / "AppIcon.icns")
    info = plistlib.loads((resources / "Info.plist").read_bytes())
    info["FuJianSourceCommit"] = commit
    info["FuJianSourceDirty"] = dirty
    (app / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
    (app / "Contents/PkgInfo").write_bytes(b"APPL????")


def build(config, destination, identity="-", universal=False):
    executables = ["FuJian", "fujian-cli"]
    try:
        commit = capture(["git", "rev-parse", "HEAD"])
    except subprocess.CalledProcessError:
        commit = "initial"
    dirty = bool(capture(["git", "status", "--porcelain"]))
    destination.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix=".fujian-build-", dir=destination.parent) as temporary:
        temp_path = Path(temporary)
        if universal:
            triples = ["arm64-apple-macosx14.0", "x86_64-apple-macosx14.0"]
            slice_dirs = []
            for triple in triples:
                cmd = ["swift", "build", "-c", config, "--triple", triple]
                run(cmd)
                slice_dirs.append(Path(capture(cmd + ["--show-bin-path"])))
            binaries = temp_path / "universal-bin"
            binaries.mkdir(parents=True, exist_ok=True)
            for exe in executables:
                run([
                    "lipo", "-create",
                    slice_dirs[0] / exe,
                    slice_dirs[1] / exe,
                    "-output", binaries / exe,
                ])
        else:
            arguments = ["swift", "build", "-c", config]
            run(arguments)
            binaries = Path(capture(arguments + ["--show-bin-path"]))

        app = temp_path / "浮笺.app"
        populate_bundle(app, binaries, ROOT / "Resources", commit, dirty)
        if universal:
            for executable in executables:
                verify_universal(app / "Contents/MacOS" / executable)
        signing = signing_arguments(identity)
        run(["codesign", "--force", *signing, app / "Contents/MacOS/fujian-cli"])
        run(["codesign", "--force", *signing, app])
        run(["codesign", "--verify", "--deep", "--strict", app])
        previous = temp_path / "previous.app"
        if destination.exists():
            destination.rename(previous)
        try:
            app.rename(destination)
        except OSError:
            if previous.exists():
                previous.rename(destination)
            raise
    print(f"Built {destination}", flush=True)
    return destination


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("configuration", nargs="?", default="release", choices=["debug", "release"])
    parser.add_argument("--output", type=Path, default=ROOT / "dist/浮笺.app")
    parser.add_argument("--identity", default=os.environ.get("CODESIGN_IDENTITY", "-"))
    parser.add_argument("--universal", action="store_true")
    args = parser.parse_args()
    build(args.configuration, args.output.resolve(), args.identity, args.universal)


if __name__ == "__main__":
    main()
