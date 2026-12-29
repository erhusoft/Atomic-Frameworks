#!/usr/bin/env python3
"""Builds the gallery and opens it.

    ./run.py                  with the SwiftUI of the system
    ./run.py --atomic         with AtomicUI
    ./run.py --both           the two, to compare them
    ./run.py --build          only builds it
    ./run.py --release        optimized
    ./run.py --page Slider    opens it at a component

Each variant is an app of its own (its own identifier), so they do not share settings and can be open together.
"""
import argparse, os, plistlib, shutil, subprocess
from pathlib import Path

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
parser.add_argument("--atomic", action="store_true")
parser.add_argument("--both", action="store_true")
parser.add_argument("--build", action="store_true")
parser.add_argument("--release", action="store_true")
parser.add_argument("--page")
options = parser.parse_args()
configuration = "release" if options.release else "debug"


def build(atomic):
    name = "Gallery Atomic" if atomic else "Gallery Nativo"
    # The two variants have different dependencies: each needs its own build folder.
    scratch = here / (".build-atomic" if atomic else ".build-native")
    environment = dict(os.environ)
    environment.pop("ATOMIC_UI", None)
    if atomic:
        environment["ATOMIC_UI"] = "1"
    subprocess.run(["swift", "build", "-c", configuration, "--scratch-path", str(scratch)],
                   cwd=here, env=environment, check=True)

    app = scratch / f"{name}.app"
    shutil.rmtree(app, ignore_errors=True)
    (app / "Contents/MacOS").mkdir(parents=True)
    (app / "Contents/Resources").mkdir()
    shutil.copy(scratch / configuration / "Gallery", app / "Contents/MacOS/Gallery")
    for bundle in (scratch / configuration).glob("*.bundle"):
        shutil.copytree(bundle, app / "Contents/Resources" / bundle.name)
    identifier = "com.erhusoft.Gallery." + ("Atomic" if atomic else "Nativo")
    (app / "Contents/Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIdentifier": identifier,
        "CFBundleName": name,
        "CFBundleDisplayName": name,
        "CFBundleExecutable": "Gallery",
        "CFBundlePackageType": "APPL",
        "CFBundleShortVersionString": "1.0",
        "CFBundleVersion": "1",
        "LSMinimumSystemVersion": "15.0",
        "NSHighResolutionCapable": True,
        "NSPrincipalClass": "NSApplication",
        "CFBundleDocumentTypes": [{
            "CFBundleTypeName": "Text", "CFBundleTypeRole": "Editor", "LSHandlerRank": "None",
            "LSItemContentTypes": ["public.plain-text"],
        }],
        # Each variant has a scheme of its own, so a link opens the one that was asked for.
        "CFBundleURLTypes": [{
            "CFBundleURLName": identifier,
            "CFBundleURLSchemes": ["gallery-atomic" if atomic else "gallery-native"],
        }],
    }))
    subprocess.run(["codesign", "--force", "--sign", "-", str(app)], check=True, stderr=subprocess.DEVNULL)
    print(app)
    return app


for atomic in ([False, True] if options.both else [options.atomic]):
    app = build(atomic)
    if not options.build:
        page = ["--env", f"GALLERY_PAGE={options.page}"] if options.page else []
        subprocess.run(["open", *page, str(app)], check=True)
