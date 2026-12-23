# Building the MacMonitor disk image

On an Apple Silicon Mac with Apple Command Line Tools and Python 3, run these commands from the repository root. The Python packages are only needed to create a disk image.

```sh
python3 -m venv build/dmg-tools
build/dmg-tools/bin/python -m pip install -r Packaging/requirements.txt
./package.sh
```

Each run creates a new directory under `build/`. The script runs model tests, compiles the app, draws the Finder background at two resolutions, builds a disk image and mounts it read-only. It checks the Applications shortcut, copies the app into a temporary folder, verifies the ad hoc signature and compares the executable and license with the originals. It prints the DMG path on success. The matching `.sha256` file is next to the DMG.

The script does not perform Developer ID signing or notarization. Disclose that limitation with every ad hoc build. Only distribute the DMG and checksum. The other files in the build directory are local working files.

For a hardware smoke test, open a terminal in the printed DMG's directory and run `"./check/桌面监控.app/Contents/MacOS/MacMonitor" --verify`. This displays temporary windows and saves local screenshots. Review the output before sharing.
