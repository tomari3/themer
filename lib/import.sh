#!/usr/bin/env bash
#
# themer import/export functionality
# Converts themes from various sources to Base16 format
#

[[ -n "${_THEMER_IMPORT_LOADED:-}" ]] && return
readonly _THEMER_IMPORT_LOADED=1

# ─────────────────────────────────────────────────────────────────────────────
# Import from pywal colors
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Import pywal colors file
# pywal uses colors 0-15 which maps directly to terminal colors
# Arguments:
#   $1 - Path to pywal colors file (typically ~/.cache/wal/colors)
#   $2 - Output theme name
# Outputs:
#   Creates theme file
#######################################
import_pywal() {
  local input_file="$1"
  local theme_name="${2:-pywal-import}"
  local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
  local output_file="${themes_dir}/${theme_name}.yaml"
  
  if [[ ! -f "$input_file" ]]; then
    die "pywal colors file not found: $input_file"
  fi
  
  # Read colors from pywal file (one hex color per line)
  local -a colors
  mapfile -t colors < "$input_file"
  
  if [[ ${#colors[@]} -lt 16 ]]; then
    die "pywal colors file must contain at least 16 colors"
  fi
  
  # Strip # from colors
  for i in "${!colors[@]}"; do
    colors[$i]="${colors[$i]#\#}"
  done
  
  # pywal color mapping:
  # color0  = Black
  # color1  = Red
  # color2  = Green
  # color3  = Yellow
  # color4  = Blue
  # color5  = Magenta
  # color6  = Cyan
  # color7  = White
  # color8-15 = Bright variants
  
  cat > "$output_file" << EOF
---
# Imported from pywal
# Source: $input_file
name: '${theme_name}'
author: 'pywal import'
variant: 'dark'
color_01: '#${colors[0]}'    # Black
color_02: '#${colors[1]}'    # Red
color_03: '#${colors[2]}'    # Green
color_04: '#${colors[3]}'    # Yellow
color_05: '#${colors[4]}'    # Blue
color_06: '#${colors[5]}'    # Magenta
color_07: '#${colors[6]}'    # Cyan
color_08: '#${colors[7]}'    # White
color_09: '#${colors[8]}'    # Bright Black
color_10: '#${colors[9]}'    # Bright Red
color_11: '#${colors[10]}'   # Bright Green
color_12: '#${colors[11]}'   # Bright Yellow
color_13: '#${colors[12]}'   # Bright Blue
color_14: '#${colors[13]}'   # Bright Magenta
color_15: '#${colors[14]}'   # Bright Cyan
color_16: '#${colors[15]}'   # Bright White
background: '#${colors[0]}'  # Background (same as black)
foreground: '#${colors[7]}'  # Foreground (same as white)
cursor: '#${colors[7]}'      # Cursor
EOF

  echo "$output_file"
}

# ─────────────────────────────────────────────────────────────────────────────
# Import from terminal app exports
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Import from iTerm2 color scheme (.itermcolors)
# Arguments:
#   $1 - Path to .itermcolors file
#   $2 - Output theme name
#######################################
import_iterm() {
  local input_file="$1"
  local theme_name="${2:-iterm-import}"
  local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
  local output_file="${themes_dir}/${theme_name}.yaml"
  
  if [[ ! -f "$input_file" ]]; then
    die "iTerm colors file not found: $input_file"
  fi
  
  # iTerm colors are in plist XML format
  # We need to extract the RGB values and convert them
  
  # Helper to extract color component
  _extract_color() {
    local name="$1"
    local component="$2"
    
    # Find the key and get the real value after it
    awk -v name="$name" -v comp="$component" '
      /<key>'"$name"'<\/key>/,/<\/dict>/ {
        if (/<key>'"$comp"' Component<\/key>/) {
          getline
          gsub(/<[^>]*>/, "")
          gsub(/^[[:space:]]+|[[:space:]]+$/, "")
          printf "%.0f", $0 * 255
          exit
        }
      }
    ' "$input_file"
  }
  
  # Convert component to hex
  _to_hex() {
    local r g b
    r=$(_extract_color "$1" "Red")
    g=$(_extract_color "$1" "Green")
    b=$(_extract_color "$1" "Blue")
    printf "%02x%02x%02x" "$r" "$g" "$b"
  }
  
  # Extract colors
  local bg fg
  bg=$(_to_hex "Background Color")
  fg=$(_to_hex "Foreground Color")
  
  cat > "$output_file" << EOF
# Imported from iTerm2
# Source: $input_file

scheme: "${theme_name}"
author: "iTerm2 import"

base00: "${bg}"
base01: "$(_to_hex "Ansi 8 Color")"
base02: "$(_to_hex "Selection Color")"
base03: "$(_to_hex "Ansi 8 Color")"
base04: "$(_to_hex "Ansi 7 Color")"
base05: "${fg}"
base06: "$(_to_hex "Ansi 15 Color")"
base07: "$(_to_hex "Ansi 15 Color")"
base08: "$(_to_hex "Ansi 1 Color")"
base09: "$(_to_hex "Ansi 9 Color")"
base0A: "$(_to_hex "Ansi 3 Color")"
base0B: "$(_to_hex "Ansi 2 Color")"
base0C: "$(_to_hex "Ansi 6 Color")"
base0D: "$(_to_hex "Ansi 4 Color")"
base0E: "$(_to_hex "Ansi 5 Color")"
base0F: "$(_to_hex "Ansi 11 Color")"
EOF

  echo "$output_file"
}

#######################################
# Import from Windows Terminal JSON
# Arguments:
#   $1 - Path to Windows Terminal settings or scheme JSON
#   $2 - Output theme name
#######################################
import_windows_terminal() {
  local input_file="$1"
  local theme_name="${2:-wt-import}"
  local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
  local output_file="${themes_dir}/${theme_name}.yaml"
  
  if [[ ! -f "$input_file" ]]; then
    die "Windows Terminal file not found: $input_file"
  fi
  
  if ! command -v jq &>/dev/null; then
    die "jq is required for Windows Terminal import"
  fi
  
  # Extract colors using jq
  # Windows Terminal uses #RRGGBB format
  local bg fg
  bg=$(jq -r '.background // .schemes[0].background // empty' "$input_file" | tr -d '#')
  fg=$(jq -r '.foreground // .schemes[0].foreground // empty' "$input_file" | tr -d '#')
  
  if [[ -z "$bg" || -z "$fg" ]]; then
    die "Could not extract colors from Windows Terminal file"
  fi
  
  cat > "$output_file" << EOF
# Imported from Windows Terminal
# Source: $input_file

scheme: "${theme_name}"
author: "Windows Terminal import"

base00: "$(jq -r '.background // .schemes[0].background // empty' "$input_file" | tr -d '#')"
base01: "$(jq -r '.black // .schemes[0].black // empty' "$input_file" | tr -d '#')"
base02: "$(jq -r '.selectionBackground // .background // .schemes[0].background // empty' "$input_file" | tr -d '#')"
base03: "$(jq -r '.brightBlack // .schemes[0].brightBlack // empty' "$input_file" | tr -d '#')"
base04: "$(jq -r '.white // .schemes[0].white // empty' "$input_file" | tr -d '#')"
base05: "$(jq -r '.foreground // .schemes[0].foreground // empty' "$input_file" | tr -d '#')"
base06: "$(jq -r '.brightWhite // .schemes[0].brightWhite // empty' "$input_file" | tr -d '#')"
base07: "$(jq -r '.brightWhite // .schemes[0].brightWhite // empty' "$input_file" | tr -d '#')"
base08: "$(jq -r '.red // .schemes[0].red // empty' "$input_file" | tr -d '#')"
base09: "$(jq -r '.brightRed // .schemes[0].brightRed // empty' "$input_file" | tr -d '#')"
base0A: "$(jq -r '.yellow // .schemes[0].yellow // empty' "$input_file" | tr -d '#')"
base0B: "$(jq -r '.green // .schemes[0].green // empty' "$input_file" | tr -d '#')"
base0C: "$(jq -r '.cyan // .schemes[0].cyan // empty' "$input_file" | tr -d '#')"
base0D: "$(jq -r '.blue // .schemes[0].blue // empty' "$input_file" | tr -d '#')"
base0E: "$(jq -r '.purple // .schemes[0].purple // empty' "$input_file" | tr -d '#')"
base0F: "$(jq -r '.brightYellow // .schemes[0].brightYellow // empty' "$input_file" | tr -d '#')"
EOF

  echo "$output_file"
}

#######################################
# Import from Xresources
# Arguments:
#   $1 - Path to Xresources file
#   $2 - Output theme name
#######################################
import_xresources() {
  local input_file="$1"
  local theme_name="${2:-xresources-import}"
  local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
  local output_file="${themes_dir}/${theme_name}.yaml"
  
  if [[ ! -f "$input_file" ]]; then
    die "Xresources file not found: $input_file"
  fi
  
  # Extract colors from Xresources format
  _get_xcolor() {
    local name="$1"
    grep -E "^\*\.?${name}:" "$input_file" | head -1 | awk '{print $2}' | tr -d '#'
  }
  
  cat > "$output_file" << EOF
# Imported from Xresources
# Source: $input_file

scheme: "${theme_name}"
author: "Xresources import"

base00: "$(_get_xcolor "background|color0")"
base01: "$(_get_xcolor "color0")"
base02: "$(_get_xcolor "color8")"
base03: "$(_get_xcolor "color8")"
base04: "$(_get_xcolor "color7")"
base05: "$(_get_xcolor "foreground|color7")"
base06: "$(_get_xcolor "color15")"
base07: "$(_get_xcolor "color15")"
base08: "$(_get_xcolor "color1")"
base09: "$(_get_xcolor "color9")"
base0A: "$(_get_xcolor "color3")"
base0B: "$(_get_xcolor "color2")"
base0C: "$(_get_xcolor "color6")"
base0D: "$(_get_xcolor "color4")"
base0E: "$(_get_xcolor "color5")"
base0F: "$(_get_xcolor "color11")"
EOF

  echo "$output_file"
}

# ─────────────────────────────────────────────────────────────────────────────
# Import command dispatcher
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Main import command
# Arguments:
#   $1 - Format (pywal, iterm, wt, xresources, auto)
#   $2 - Input file
#   $3 - Theme name (optional)
#######################################
cmd_import() {
  local format=""
  local input_file=""
  local theme_name=""
  
  # Parse arguments
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -f|--format)
        format="$2"
        shift 2
        ;;
      -n|--name)
        theme_name="$2"
        shift 2
        ;;
      -h|--help)
        cat << EOF
Usage: themer import [OPTIONS] <file>

Import a theme from external format.

Options:
    -f, --format FORMAT    Source format (auto-detected if omitted)
    -n, --name NAME        Name for the imported theme

Supported formats:
    pywal       pywal colors file (~/.cache/wal/colors)
    iterm       iTerm2 .itermcolors file
    wt          Windows Terminal JSON scheme
    xresources  X11 .Xresources file
    auto        Auto-detect from file extension/content

Examples:
    themer import ~/.cache/wal/colors
    themer import -f iterm ~/Downloads/Dracula.itermcolors -n dracula
    themer import -f wt settings.json -n my-wt-theme
EOF
        exit 0
        ;;
      -*)
        die "Unknown option: $1"
        ;;
      *)
        input_file="$1"
        shift
        ;;
    esac
  done
  
  if [[ -z "$input_file" ]]; then
    die "Usage: themer import [OPTIONS] <file>"
  fi
  
  if [[ ! -f "$input_file" ]]; then
    die "File not found: $input_file"
  fi
  
  # Auto-detect format if not specified
  if [[ -z "$format" ]]; then
    case "$input_file" in
      *.itermcolors) format="iterm" ;;
      *.json)        format="wt" ;;
      *Xresources*|*xresources*|*.Xdefaults) format="xresources" ;;
      */wal/colors|*/wal/colors.*) format="pywal" ;;
      *)
        # Try to detect from content
        if head -5 "$input_file" | grep -q "<!DOCTYPE plist"; then
          format="iterm"
        elif head -1 "$input_file" | grep -q "^#[0-9a-fA-F]"; then
          format="pywal"
        elif head -1 "$input_file" | grep -q "^\*\.\?color"; then
          format="xresources"
        elif file "$input_file" | grep -q "JSON"; then
          format="wt"
        else
          die "Could not auto-detect format. Use -f to specify."
        fi
        ;;
    esac
  fi
  
  # Generate theme name from filename if not specified
  if [[ -z "$theme_name" ]]; then
    theme_name=$(basename "$input_file")
    theme_name="${theme_name%.*}"
    theme_name="${theme_name//[^a-zA-Z0-9_-]/-}"
  fi
  
  info "Importing from $format format..."
  
  local output_file
  case "$format" in
    pywal)      output_file=$(import_pywal "$input_file" "$theme_name") ;;
    iterm)      output_file=$(import_iterm "$input_file" "$theme_name") ;;
    wt)         output_file=$(import_windows_terminal "$input_file" "$theme_name") ;;
    xresources) output_file=$(import_xresources "$input_file" "$theme_name") ;;
    *)          die "Unknown format: $format" ;;
  esac
  
  info "Imported theme: $theme_name"
  info "Saved to: $output_file"
  echo ""
  echo "To use: themer set $theme_name"
}
