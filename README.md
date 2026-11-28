# psz-port — Phantasy Star Zero (Godot 4 Clean-Room BYO-ROM Edition)

A clean-room, open-source **Godot 4.7+** engine port of **Phantasy Star Zero** (Nintendo DS, USA `NTR-C24E`) designed to run 100% offline with a user-supplied legally dumped `.nds` ROM.

> **Legal Notice:** This repository contains **zero copyrighted ROM data, textures, 3D models, audio, or extracted game tables**. You must supply your own legitimately dumped copy of *Phantasy Star Zero* (USA) on first launch.

## How BYO-ROM Import Works

On first launch (`res://scenes/frontend/rom_setup.tscn`), select or drag-and-drop your `.nds` ROM file:

- **Target ROM:** *Phantasy Star Zero* (USA, game code `NTR-C24E`, 128 MB)
- **Retail Reference SHA-256:** `a4fb8d5b2768b1f9b1d0bfbee1a913bcef487a729133ba11797c2cec936f4156` (valid `C24E` ROMs and fan patches are also accepted)
- **Pure-GDScript Pipeline (`scripts/rom_import/`):**
  - Parses the NDS header, FNT/FAT NitroFS tables, ARM9/Overlay BLZ decompression, and `ZPR` / `ZARC` / `NARC` / `DSIF` containers with zero external tools or native plugins.
  - Upfront core import (~8–10 seconds) extracts item/enemy/quest/shop/drop/class/mag tables, VN story scripts, ending credits, boot/title logos, 47 action palette icons, core UI backgrounds, and 400+ SFX into `user://rom_data/` and `user://rom_assets/`.
  - Field stages, 3D NSBMD/NSBTX/NSBCA models & skeletal animations, collision/setdata/deploy files, portraits/textures, stage UV animations, and synthesized `SDAT` SSEQ/STRM music are decoded lazily on demand and cached under `user://`.
  - To re-import or clear the extracted cache later, open **Pause Menu -> System -> Clear ROM Cache & Re-import**.

## Running

1. Install **Godot 4.7.2+** (`Standard` build with Forward+/Mobile/Compatibility renderers).
2. Open `project.godot` and press **Play** (Desktop, Android, or Web HTML5 export).
3. On first boot, select your `C24E` `.nds` file (supports file picker on Desktop/Android/Web and drag-and-drop on Desktop).

### Controls (Default)

- **Move:** `WASD` / Left Stick / D-Pad
- **Camera Rotate Left/Right & Reset:** `Q` / `R` (or `L` / `R` bumpers)
- **Action Palette Primary (A / X / Y):** `J` / `I` / `Space` (`B` palette toggle: hold `Alt` or `Shift` / `R`)
- **Menu / Start:** `Esc` / `P` / Start button
- **Toggle Widescreen (1280x720) / Classic DS Dual-Screen:** `F2`

## Play Online / Prebuilt Downloads (GitHub Actions CD)

- **Web (GitHub Pages):** Play directly in a modern browser at **https://kion-dgl.github.io/psz-port/** (automatically deployed from `main`). Supply your own `.nds` ROM via the in-browser file picker; it streams cleanly to browser IndexedDB.
- **Desktop & Android CI Artifacts:** Every push to `main` builds Linux (`x86_64`), Windows (`x86_64`), macOS (`universal`), and Android (`arm64-v8a` APK) artifacts in GitHub Actions (`CD — Build Desktop, Android & Deploy Web`).
- **Tagged GitHub Releases:** Pushing a `v*` tag (e.g. `git tag v0.1.0 && git push --tags`) or dispatching CD with `create_release=true` publishes a GitHub Release with all Desktop archives and the Android APK attached.

## Local Web & Native Builds

- **Web:** Run `./tools/build_web.sh` (requires Godot Web export templates), then `python3 tools/serve_web.py` and open `http://127.0.0.1:8080/`. The ROM setup screen includes a chunked HTML5 file picker that streams the `.nds` ROM directly to IndexedDB `user://rom/psz.nds`.
- **Desktop / Android:** Export using the `Linux`, `Windows Desktop`, `macOS`, or `Android` presets in `export_presets.cfg`.

## Verification (Requires Your Own ROM)

```bash
PSZ_TEST_ROM=/path/to/psz-usa.nds godot --headless --path . res://tests/verify_byo_rom.tscn
```

Syntax check without a ROM:
```bash
godot --headless --path . res://tests/verify_syntax.tscn
```
