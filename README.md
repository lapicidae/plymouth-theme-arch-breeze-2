# Arch Breeze 2 - Plymouth Theme

<!-- ![Theme Preview](preview.png) -->
<img src="preview.png" alt="Theme Preview" width="400" height="225">
<img src="arch_logo.png" alt="Arch Logo" width="400" height="300">

A Plymouth theme for Arch Linux based on the KDE Breeze aesthetic.  
Refactored to support various screen resolutions, as well as a command-line tool for customizing the layout.

## Technical Features

- **Color Themes:** Switch between Dark and Light modes via configuration variable.
- **Atomic Customization:** Includes `customisator.sh`, a system-utility-grade script for safe, menu-driven background and asset selection.
- **Smart Resolution Handling:** Optimized for both **4K (2160p)** and **Standard** displays with native asset sets.
- **Asset Overwrite System:** Implements a priority-based loading logic. The script checks `assets/overwrite/` first, falling back to resolution-specific assets only if no custom assets are present.
- **Dynamic Layout:** Designed to scale dynamically across most screen resolutions without requiring manual adjustments in `plymouthd.conf`.

## Project Structure

```text
plymouth-theme-arch-breeze-2/
├── arch-breeze-2.plymouth    # Theme configuration
├── script                    # Plymouth boot script logic
├── assets/
│   ├── 2160p/                # High-DPI assets (3840x2160)
│   ├── default/              # Standard assets
│   ├── overwrite/            # Dynamic image overrides (for customization)
│   └── scalable/             # SVG source files
├── tools/
│   ├── customisator.sh       # The main configuration utility
│   ├── theme-test.sh         # Test the theme in a windowed environment
│   └── assets-convert.sh     # Developer tool for SVG to PNG conversion
└── dist/arch/                # PKGBUILD and Arch Linux install hooks
```

## Installation

### Manual Installation

1. Copy the runtime theme files to the system themes folder:
   ```bash
   sudo mkdir -p /usr/share/plymouth/themes/arch-breeze-2/assets/overwrite
   sudo cp -a arch-breeze-2.plymouth script arch_logo.png preview.png /usr/share/plymouth/themes/arch-breeze-2/
   sudo cp -a assets/default assets/2160p /usr/share/plymouth/themes/arch-breeze-2/assets/
   ```
2. Apply the theme and rebuild initramfs:
   ```bash
   sudo plymouth-set-default-theme -R arch-breeze-2
   ```

### Arch Linux (PKGBUILD)

If you are using the provided `PKGBUILD`:

```bash
cd dist/arch
makepkg -si
```

## Customization

The theme offers two layers of customization: Visual Mode and an Asset Overlay System.

- **Visual Mode (Light/Dark):** The core color scheme can be toggled via the `Theme.Settings.Mode` variable within the [script](script#L18). This adjusts background colors, text contrast, and input field styles globally to ensure optimal readability.
- **Asset Overlay System:** The boot script implements a priority-based loading logic. It checks the `assets/overwrite/` folder first. If a file or symlink (e.g., `logo.png`) exists there, it takes precedence; otherwise, the script falls back to the resolution-matched system assets.

### Using the Customisator (Recommended)

The customization utility should be run from the directory where you extracted the theme (after installation).

```bash
# From your local project folder:
sudo ./tools/customisator.sh
```

Alternatively, if you've already installed the theme (e.g., via PKGBUILD), you can run the following command:

```bash
sudo /usr/lib/plymouth-theme-arch-breeze-2/customisator
```

- **Auto-Detection:** It identifies if your system is 4K.
- **Safety:** Uses atomic `mv` operations to ensure your boot screen never breaks.
- **Diagnostics:** Detects and fixes broken symlinks automatically.

### Manual Overwrite

You can manually point symlinks to your preferred variants:

```bash
# Example: Set a specific white logo for 4K
sudo ln -sf ../2160p/logo_symb_white.png /usr/share/plymouth/themes/arch-breeze-2/assets/overwrite/logo.png
```

## Testing

You don't need to reboot to see your changes. Use the provided test script:

```bash
./tools/theme-test.sh
```

## Requirements

- **Plymouth:** Graphical boot splash screen
- **Noto Sans Fonts:** Optional, but recommended for optimal text output

## License

MIT

## Credits

- **[Jiri Tyr](https://github.com/jtyr/plymouth-theme-arch-breeze)**: Original design and script logic
- **[lapicidae](https://github.com/lapicidae)**: Graphics, UI/UX enhancements, and Vibe Coding
- **Gemini 3 Flash**: Script refactoring, dynamic resolution logic, and automated asset management
