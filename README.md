# themer

A universal theme manager for your system. One command to rule them all.

```bash
themer set tokyo-night
# That's it. Everything updates.
```

## Philosophy

**"Manage OS themes"** - themer is the single source of truth for your system's color scheme.

- **One command** changes everything: terminals, editors, bars, scripts
- **Source-based** integration for scriptable apps (SketchyBar, polybar, shell prompts)
- **Native output** for apps with theme files (Alacritty, Kitty, Neovim, WezTerm, tmux)
- **Hook system** for anything else
- **Import themes** from pywal, iTerm2, Windows Terminal, and more

## Installation

### From Source (Local Development)

```bash
# Clone the repository
git clone https://github.com/user/themer.git
cd themer

# Option 1: Install system-wide
sudo make install

# Option 2: Run directly from source (for development)
# Add to your .bashrc or .zshrc:
export PATH="/path/to/themer/bin:$PATH"

# Initialize themer (creates directories and default config)
themer init

# Copy sample themes to your config
cp share/themer/themes/*.yaml ~/.config/themer/themes/
```

### Homebrew (coming soon)

```bash
brew install themer
```

### Dependencies

- `bash` >= 4.0
- `jq` (for JSON theme parsing)

```bash
# macOS
brew install jq

# Ubuntu/Debian
sudo apt install jq
```

## Quick Start

```bash
# 1. Initialize (creates config and directories)
themer init

# 2. Copy sample themes (if installing from source)
cp /path/to/themer/share/themer/themes/*.yaml ~/.config/themer/themes/

# 3. List available themes
themer list

# 4. Set a theme
themer set tokyo-night

# 5. Add shell integration to your .bashrc/.zshrc
echo 'source "$(themer env)"' >> ~/.bashrc

# 6. Preview colors
themer preview
```

## Usage

```
themer <command> [options]

Commands:
    set <theme>       Set active theme (regenerates all outputs)
    get <color>       Get a single color value
    apply             Regenerate outputs for current theme
    list              List available themes
    list-formats      List supported output formats
    preview           Preview theme colors in terminal
    import <file>     Import theme from external format
    init              Initialize configuration
    validate <file>   Validate a theme file
    env               Print path to sourceable shell file

Options:
    -v, --verbose     Verbose output
    -q, --quiet       Suppress non-error output
    -h, --help        Show help
```

## Theme Format

Themes use the Gogh/terminal color format with 16 ANSI colors plus background, foreground, and cursor:

```yaml
---
name: 'My Theme'
author: 'Your Name'
variant: 'dark'              # or 'light'
color_01: '#282828'          # Black (ANSI 0)
color_02: '#cc241d'          # Red (ANSI 1)
color_03: '#98971a'          # Green (ANSI 2)
color_04: '#d79921'          # Yellow (ANSI 3)
color_05: '#458588'          # Blue (ANSI 4)
color_06: '#b16286'          # Magenta (ANSI 5)
color_07: '#689d6a'          # Cyan (ANSI 6)
color_08: '#a89984'          # White (ANSI 7)
color_09: '#928374'          # Bright Black (ANSI 8)
color_10: '#fb4934'          # Bright Red (ANSI 9)
color_11: '#b8bb26'          # Bright Green (ANSI 10)
color_12: '#fabd2f'          # Bright Yellow (ANSI 11)
color_13: '#83a598'          # Bright Blue (ANSI 12)
color_14: '#d3869b'          # Bright Magenta (ANSI 13)
color_15: '#8ec07c'          # Bright Cyan (ANSI 14)
color_16: '#ebdbb2'          # Bright White (ANSI 15)
background: '#282828'        # Background
foreground: '#ebdbb2'        # Foreground (Text)
cursor: '#ebdbb2'            # Cursor
```

This format is compatible with the [Gogh](https://github.com/Gogh-Co/Gogh) theme collection (200+ themes available).

## Configuration

Initialize with `themer init`, then edit `~/.config/themer/config.toml`:

```toml
[themer]
default_theme = "tokyo-night"

[outputs]
# Enable/disable specific outputs
enabled = ["shell", "alacritty", "kitty", "nvim", "wezterm", "tmux", "css"]

# Custom output paths
[outputs.alacritty]
path = "~/.config/alacritty/theme.toml"
reload = "touch ~/.config/alacritty/alacritty.toml"

[outputs.kitty]
path = "~/.config/kitty/theme.conf"
reload = "kill -SIGUSR1 $(pgrep kitty)"

# Application reload hooks
[hooks]
sketchybar = "sketchybar --reload"
polybar = "polybar-msg cmd restart"
```

## Importing Themes

Import themes from other tools:

```bash
# From pywal
themer import ~/.cache/wal/colors -n my-pywal-theme

# From iTerm2
themer import ~/Downloads/Dracula.itermcolors -n dracula

# From Windows Terminal
themer import settings.json -n my-wt-theme

# From Xresources
themer import ~/.Xresources -n my-x-theme
```

## Integrating Applications

### Tier 1: Apps with Theme Files

Generated files live in `~/.config/themer/generated/`. Point your app at them:

**Alacritty** (`~/.config/alacritty/alacritty.toml`):
```toml
import = ["~/.config/themer/generated/alacritty.toml"]
```

**Kitty** (`~/.config/kitty/kitty.conf`):
```
include ~/.config/themer/generated/kitty.conf
```

**Neovim** (`~/.config/nvim/init.lua`):
```lua
local colors = dofile(vim.fn.expand("~/.config/themer/generated/nvim.lua"))
colors.setup()
```

**WezTerm** (`~/.config/wezterm/wezterm.lua`):
```lua
local colors = dofile(wezterm.config_dir .. "/colors.lua")
config.colors = colors
```

**tmux** (`~/.config/tmux/tmux.conf`):
```
source-file ~/.config/themer/generated/tmux.conf
```

### Tier 2: Scriptable Apps (SketchyBar, polybar, shell prompts)

Source the color variables:

**SketchyBar** (`~/.config/sketchybar/sketchybarrc`):
```bash
#!/bin/bash
source "${XDG_CONFIG_HOME:-$HOME/.config}/themer/generated/colors.sh"

sketchybar --bar height=32 \
           color="${THEMER_BG_0x}" \
           border_color="${THEMER_ACCENT_0x}"
```

**Shell Prompt** (`.bashrc`):
```bash
source "$(themer env)"
PS1="\[\e[38;2;${THEMER_ACCENT_RGB}m\]\u@\h\[\e[0m\]:\w\$ "
```

### Tier 3: Custom Hooks

Create executable scripts in `~/.config/themer/hooks/` or configure in `config.toml`:

```toml
[hooks]
sketchybar = "sketchybar --reload"
dunst = "killall dunst; dunst &"
```

## Available Color Variables

After `source "$(themer env)"`:

| Variable | Description |
|----------|-------------|
| `THEMER_BG` | Background color (#RRGGBB) |
| `THEMER_FG` | Foreground color (#RRGGBB) |
| `THEMER_BLACK`, `THEMER_RED`, etc. | ANSI colors |
| `THEMER_BRIGHT_BLACK`, etc. | Bright ANSI colors |
| `THEMER_COLOR_01` - `THEMER_COLOR_16` | Raw ANSI colors |
| `THEMER_*_0x` | 0xAARRGGBB format (for macOS APIs) |
| `THEMER_*_RGB` | R,G,B format |
| `THEMER_*_HEX` | RRGGBB (no # prefix) |

## Output Formats

| Format | File | Description |
|--------|------|-------------|
| Shell | `colors.sh` | Sourceable variables |
| JSON | `colors.json` | Machine-readable |
| CSS | `colors.css` | CSS custom properties |
| Alacritty | `alacritty.toml` | Alacritty 0.13+ |
| Kitty | `kitty.conf` | Kitty terminal |
| Neovim | `nvim.lua` | Lua colorscheme |
| WezTerm | `wezterm.lua` | WezTerm terminal |
| tmux | `tmux.conf` | tmux status bar |
| Xresources | `xresources` | X11 resources |

## License

MIT
