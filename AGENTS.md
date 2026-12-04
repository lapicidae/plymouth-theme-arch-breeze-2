# AGENTS.md

Repository guidelines, invariants, and pitfalls for `lapicidae/plymouth-theme-arch-breeze-2` — a KDE Breeze-inspired Plymouth boot splash theme for Arch Linux with native 4K (`2160p`) and standard (`default`) assets, Dark/Light visual modes, symlink-based asset overrides (`tools/customisator.sh`), and Arch Linux packaging (`dist/arch/`).

## Core Rules

- **KISS & DRY**: Keep changes minimal, idiomatic, and free of duplication. Edit existing files directly; do not introduce unnecessary helper scripts or wrappers.
- **Stay in scope**: Only read and modify files inside this repository, and restrict edits strictly to what was requested. Do not refactor, reformat, clean up, delete, or revert unrelated files, untracked files, or untouched lines unless explicitly asked.
- **Decision making**: Prioritize consistency with the existing architecture. If a change deviates significantly or requires adjustments beyond the original scope, ask for clarification and approval first.
- **Workflow**: For non-trivial or multi-file changes, present a short plan for review and wait for approval before modifying files.
- **Language & commits**: Write code, comments, `README.md`, and single-line commit messages (Conventional Commits, imperative mood, `<= 72` chars, no trailing period) in English.
- **Verify changes**: Always run all applicable commands in [Validation & Local Testing](#validation--local-testing) before finishing.

## Validation & Local Testing

Run all applicable non-privileged checks before finishing:

```bash
# Shell syntax & lint (must pass with zero warnings)
bash -n tools/assets-convert.sh tools/customisator.sh tools/theme-test.sh dist/arch/PKGBUILD dist/arch/plymouth-theme-arch-breeze-2.install
shellcheck tools/assets-convert.sh tools/customisator.sh tools/theme-test.sh dist/arch/PKGBUILD
shellcheck -s bash dist/arch/plymouth-theme-arch-breeze-2.install

# Arch Linux packaging checks (when modifying dist/arch/)
namcap dist/arch/PKGBUILD
sha256sum dist/arch/plymouth-theme-arch-breeze-2.hook
(cd dist/arch && makepkg --printsrcinfo) | diff -u dist/arch/.SRCINFO -

# Non-privileged CLI smoke check
./tools/theme-test.sh help
```

Interactive / privileged tools (require root, a live Plymouth installation, or `inkscape` — only run when explicitly testing those paths):

```bash
# Dry-run the configurator against the installed theme without modifying disk
DRY_RUN=1 sudo ./tools/customisator.sh

# Preview theme modes in Plymouth (splash|message|password|question|upgrade|all)
./tools/theme-test.sh all
DEBUG=true ./tools/theme-test.sh splash   # writes /var/log/plymouth-debug.log

# Regenerate PNGs from SVG sources (requires inkscape)
./tools/assets-convert.sh <HEIGHT> "assets/scalable/<pattern>.svg" -o assets/<res> -f
```

## Repository Layout & Sync

- **Active files**: `arch-breeze-2.plymouth`, `script`, `assets/scalable/*.svg`, `assets/{default,2160p}/*.png`, `assets/overwrite/.gitignore`, `arch_logo.png`, `preview.png`, `tools/{customisator.sh,theme-test.sh,assets-convert.sh}`, `dist/arch/{PKGBUILD,.SRCINFO,plymouth-theme-arch-breeze-2.hook,plymouth-theme-arch-breeze-2.install}`, `.gitignore`, `LICENSE`, `README.md`.
- **Sync invariants**:
  - **Theme name & install path**: Keep `arch-breeze-2` and `/usr/share/plymouth/themes/arch-breeze-2` aligned across `arch-breeze-2.plymouth`, `tools/customisator.sh`, `dist/arch/PKGBUILD`, `dist/arch/plymouth-theme-arch-breeze-2.hook`, `dist/arch/plymouth-theme-arch-breeze-2.install`, and `README.md`.
  - **Asset naming & resolution parity**: Keep PNG filenames and relative default symlinks (`logo.png -> logo_symb.png`, `logo_full.png -> logo_full_light.png`) consistent across `assets/default/` and `assets/2160p/`, with matching SVG sources and relative symlinks (`logo.svg -> logo_symb.svg`, `logo_full.svg -> logo_full_light.svg`) in `assets/scalable/`. `tools/customisator.sh` discovers asset groups by the prefix before the first `_` (`<prefix>_*.png`), treats `<prefix>.png` as the default, and only renders menus for prefixes with more than one file (`logo`, `spinner`).
  - **Mode assignment in `script`**: `tools/customisator.sh` parses and edits `Theme.Settings.Mode = "dark";` via `grep -oP 'Theme.Settings.Mode = "\K[^"]+'` and `sed -i`. Preserve that exact syntax in `script`, and update the line link in `README.md` (`script#L18`) if it moves.
  - **Arch packaging sync (`dist/arch/`)**: After any edit to `PKGBUILD`, regenerate `.SRCINFO` via `(cd dist/arch && makepkg --printsrcinfo > .SRCINFO)`. After any edit to `plymouth-theme-arch-breeze-2.hook`, update its `sha256sums` entry in both `PKGBUILD` and `.SRCINFO`. Keep the installed `customisator` path (`/usr/lib/plymouth-theme-arch-breeze-2/customisator`, using `${pkgname%-git}` for `_libdir` in `PKGBUILD`), `post_install` output in `plymouth-theme-arch-breeze-2.install`, and `README.md` aligned.

## Theme Script & Asset Architecture

Files: `arch-breeze-2.plymouth`, `script`, `assets/`

- **Plymouth Script engine**: `arch-breeze-2.plymouth` loads `ModuleName=script` pointing to `/usr/share/plymouth/themes/arch-breeze-2/script`. There is no offline parser/linter for Plymouth Script; syntax or runtime errors abort or blank the splash — always test script edits via `DEBUG=true ./tools/theme-test.sh` and check `/var/log/plymouth-debug.log`.
- **Visual modes**: `Theme.Settings.Mode` (`"dark"` default, `"light"` alternative) sets normalized `0.0–1.0` RGB values for `Theme.Color.{Background,Text,Input}`.
- **Resolution detection & simulation**: `GetScreenHeight() >= 2160` selects `assets/2160p/` and 4K font/padding constants (`Noto Sans, Sans` 30/40/20); smaller heights select `assets/default/` (15/20/10). Always keep `Theme.Sim.Active = 0` in committed code.
- **Priority asset loading (`LoadSmartAsset`)**: Checks `assets/overwrite/<file>` first, then falls back to `Theme.Dir.Base` (`assets/2160p/` or `assets/default/`). Missing required assets (`spinner.png`, `logo.png`, `entry.png`, `bullet.png`) trigger `AssertAssetExists` → `Plymouth.Quit()`; `lock.png` is optional (`if (Global.Lock.Object.Image)`).
- **Render loop & Z-layers**: `refresh_callback` rotates the spinner across 64 lazily cached frames (`Global.RotationCache`) while no dialog is active and drives newest-bullet alpha fade-in during password input. Password prompts and questions render above `entry.png` (`Global.Dialog.Object.MessageSprite`), typed question `response_text` and optional placeholders render inside `entry.png` (`Global.Dialog.Object.InputSprite`), question hints use `Theme.Color.Text.*` below `entry.png`, and `Plymouth.SetHideMessageFunction(hide_message_callback)` hides system messages (`Global.Message.Sprite`). Password bullets scroll horizontally within the `entry.png` bounds (offset past `lock.png` when present). Keep `Theme.Z.*` stacking order monotonic (`Background < Spinner < Logo < EntryBox < Bullets < LockIcon < DialogMessage < SystemMessage < HintMessage`).
- **Pre-rendered asset dimensions**:
  - `assets/default/`: `logo*.png` height 120px (`logo_symb` 120×120), `spinner*.png` 32×32, `entry.png` 274×32, `bullet.png` 17×23, `lock.png` 20×20.
  - `assets/2160p/`: `logo*.png` height 512px (`logo_symb` 512×512), `spinner*.png` 128×128, `entry.png` 600×70, `bullet.png` 51×70, `lock.png` 40×40.
  - `tools/assets-convert.sh` skips symbolic links by default (pass `-s` to follow); keep `logo.png` and `logo_full.png` as relative symlinks rather than duplicate PNG files.

## Tooling & Arch Packaging

Files: `tools/{customisator.sh,theme-test.sh,assets-convert.sh}`, `dist/arch/`

- **`tools/customisator.sh`**:
  - Targets the **installed** theme path (`/usr/share/plymouth/themes/arch-breeze-2`), not the repository checkout, and re-executes itself via `sudo -E` when not root. Honor `DRY_RUN=1` in every filesystem-mutating path (including `configure_theme_mode`).
  - Creates **relative** symlinks (`../<RES_FOLDER>/<file>`) in `assets/overwrite/` atomically via a temporary link + `mv -f`, resolves symlink targets without dereferencing via `realpath -ms` (so default symlinks like `logo.png -> logo_symb.png` remain distinct and resettable), backs up non-symlink regular files as `<target>.<epoch>.bak`, resets to default by removing the symlink, flags broken links and cross-resolution overrides, and adapts to terminal geometry via `tput`.
  - Excludes `overwrite` and `scalable` (and directories without PNGs) from the resolution menu, and detects 4K+ displays via `/sys/class/graphics/fb0/virtual_size` (height `>= 2160`).
  - Only prompts for `plymouth-set-default-theme -R arch-breeze-2` when `CHANGES_MADE=1` (and checks command availability + exit status).
- **`tools/theme-test.sh`**:
  - Validates `mode` before auto-elevating via `sudo -E` (preserving `DEBUG`) for all modes except `help`, and registers `trap cleanup INT TERM EXIT` right before `prepare_daemon` so interrupted runs do not leave `plymouthd` hanging.
- **`dist/arch/` packaging**:
  - `PKGBUILD` builds `plymouth-theme-arch-breeze-2-git` (`arch=('any')`, `provides`/`conflicts`: `plymouth-theme-arch-breeze-2`, VCS `pkgver()` → `r<count>.<shortsha>`), installs every `assets/*/` directory except `scalable` (creating `assets/overwrite/` even when empty of PNGs) using `cp -P` + `chmod 644` on regular files so relative symlinks are preserved, plus `tools/customisator.sh` at `/usr/lib/plymouth-theme-arch-breeze-2/customisator`, the pacman `PostTransaction` upgrade hook (`plymouth-theme-arch-breeze-2.hook` — rebuilds initramfs only when `arch-breeze-2` is the active theme), `LICENSE`, and `README.md`.
  - `pre_remove()` in `plymouth-theme-arch-breeze-2.install` resolves relative and broken symlinks in `assets/overwrite/` via `readlink -m` and removes those pointing inside `${_theme_dir}`.
  - `post_remove()` resets the active theme to `breeze` (falling back to `details`) if `arch-breeze-2` was active.

## Code Style & Safety Guardrails

- **Indentation & style**:
  - `tools/*.sh`: **strictly follow the Google Shell Style Guide** (Bash `#!/bin/bash`, `#######` function header blocks documenting `Globals`/`Arguments`/`Outputs`/`Returns`, `main "$@"` entrypoint, `readonly` `UPPER_CASE` constants, `local` `snake_case` variables declared separately from command substitutions, `[[ ... ]]` and `(( ... ))`, `$(...)` command substitution, quoted expansions, error messages to `>&2`), with the repository's literal-tab indentation convention (`# vim: ts=4 sw=4 noet:`, `# kate: space-indent off; indent-width 4; mixed-indent off;`).
  - `script`: 4 spaces, column-aligned `=` assignments in configuration blocks, C-style `/* ... */` comments, and Doxygen-style function headers.
  - `dist/arch/PKGBUILD` and `dist/arch/plymouth-theme-arch-breeze-2.install`: 2 spaces (`# vim:set ts=2 sw=2 et:`); keep `# shellcheck disable=SC2148,SC2034,SC2154` in `PKGBUILD`.
- **Git & untracked hygiene**:
  - Never commit files inside `assets/overwrite/` other than `assets/overwrite/.gitignore`, and never commit `*.code-workspace` files.
  - Never commit tokens, credentials, or secrets, and never push git commits unless explicitly asked.
- **System safety**:
  - Never run `plymouth-set-default-theme -R`, `mkinitcpio`, `makepkg -si`, or unguarded `sudo` system-modifying commands unless explicitly asked by the user.
