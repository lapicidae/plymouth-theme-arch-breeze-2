# Arch Breeze 2 - Plymouth Theme
<!-- ![Theme Preview](preview.png) -->
<img src="preview.png" alt="Theme Preview" width="400" height="225">

A Plymouth theme for Arch Linux based on the KDE Breeze aesthetic.  
Version 2 has been refactored to handle different screen resolutions.

## Technical Features
* **Atomic Customization:** Includes `customisator.sh`, a system-utility-grade script for safe, menu-driven asset selection.
* **Smart Resolution Handling:** Optimized for both **4K (2160p)** and **Standard** displays with native asset sets.
* **Asset Priority:** The script looks for images in `assets/overwrite/` first. If not found, it selects assets from the resolution-specific folder (`2160p` or `default`).
* **Dynamic Layout:** This should work with most screen resolutions without having to change the scaling settings in 'plymouthd.conf'.

## Project Structure

```text
arch-breeze-2/
├── arch-breeze-2.plymouth   # Theme configuration
├── script                    # Plymouth boot script logic
├── assets/
│   ├── 2160p/                # High-DPI assets (3840x2160)
│   ├── default/              # Standard assets
│   └── overwrite/            # Active symlinks (overrides defaults)
├── tools/
│   ├── customisator.sh       # The main configuration utility
│   ├── theme-test.sh         # Test the theme in a windowed environment
│   └── assets-convert.sh     # Developer tool for SVG to PNG conversion
└── dist/arch/                # PKGBUILD and Arch Linux install hooks
```

## Installation

### Manual Installation
1. Copy the theme directory to the system themes folder:
   ```bash
   sudo cp -r arch-breeze-2 /usr/share/plymouth/themes/
   ```
2. Apply the theme and rebuild initramfs:
   ```bash
   sudo plymouth-set-default-theme -R arch-breeze-2
   ```

## Customization
The theme uses an **Overlay System**. The boot script checks the `assets/overwrite/` folder first. If a symlink (e.g., `logo.png`) exists there, it is used; otherwise, the script falls back to the resolution-matched system asset.

### Using the Customisator (Recommended)
The customization utility should be run from the directory where you extracted the theme (before or after installation), as it requires relative access to the `assets` folders.

```bash
# From your local project folder:
sudo ./tools/customisator.sh
```

Alternatively, if you have already installed the theme, navigate to the system directory:
```bash
cd /usr/share/plymouth/themes/arch-breeze-2
sudo ./tools/customisator.sh
```

* **Auto-Detection:** It identifies if your system is 4K.
* **Safety:** Uses atomic `mv` operations to ensure your boot screen never breaks.
* **Diagnostics:** Detects and fixes broken symlinks automatically.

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
* **Plymouth:** Boot animation system.
* **Noto Sans Fonts:** Required for text rendering.

## License
MIT

## Credits
* **[Jiri Tyr](https://github.com/jtyr/plymouth-theme-arch-breeze)**: Original design and script logic
* **[lapicidae](https://github.com/lapicidae)**: Graphics, UI/UX enhancements, and Vibe Coding
* **Gemini 3 Flash**: Script refactoring, dynamic resolution logic, and automated asset management
