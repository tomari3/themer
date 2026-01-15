#!/usr/bin/env bash
#
# themer subcommands
#

# Source dependencies
_script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${_script_dir}/parser.sh"
source "${_script_dir}/generators.sh"

# ─────────────────────────────────────────────────────────────────────────────
# cmd_set - Set active theme and regenerate outputs
# ─────────────────────────────────────────────────────────────────────────────

cmd_set() {
  if [[ $# -lt 1 ]]; then
    die "Usage: themer set <theme>"
  fi
  
  # Load configuration
  load_config
  
  local theme="$1"
  local theme_path
  
  theme_path=$(get_theme_path "$theme") || die "Theme not found: $theme"
  
  info "Setting theme: $theme"
  
  # Update current theme
  set_current_theme "$theme"
  
  # Regenerate all outputs
  cmd_apply
  
  info "Theme set successfully"
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_apply - Regenerate all outputs for current theme
# ─────────────────────────────────────────────────────────────────────────────

cmd_apply() {
  # Load configuration
  load_config
  
  local current_theme
  current_theme=$(get_current_theme)
  
  if [[ -z "$current_theme" ]]; then
    die "No theme set. Use 'themer set <theme>' first."
  fi
  
  local theme_path
  theme_path=$(get_theme_path "$current_theme") || die "Theme not found: $current_theme"
  
  info "Applying theme: $current_theme"
  
  # Parse theme
  parse_theme "$theme_path"
  get_semantic_mappings
  
  # Store theme name for generators
  export THEME_NAME="$current_theme"
  
  local generated_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/generated"
  mkdir -p "$generated_dir"
  
  # Generate enabled outputs
  local output_path
  for output_name in "${!THEMER_GENERATORS[@]}"; do
    if is_output_enabled "$output_name"; then
      output_path=$(get_output_path "$output_name")
      
      # Ensure parent directory exists for custom paths
      mkdir -p "$(dirname "$output_path")"
      
      debug "Generating ${output_name} -> ${output_path}"
      "${THEMER_GENERATORS[$output_name]}" > "$output_path"
    fi
  done
  
  # Run all hooks (from config and hook scripts)
  run_all_hooks
  
  info "Theme applied successfully"
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_get - Get a single color value
# ─────────────────────────────────────────────────────────────────────────────

cmd_get() {
  local format="hex"  # default format
  local color_name=""
  
  # Parse arguments
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --hex)   format="hex"; shift ;;
      --0x)    format="0x"; shift ;;
      --rgb)   format="rgb"; shift ;;
      --raw)   format="raw"; shift ;;
      -*)      die "Unknown option: $1" ;;
      *)
        if [[ -z "$color_name" ]]; then
          color_name="$1"
        else
          die "Unexpected argument: $1"
        fi
        shift
        ;;
    esac
  done
  
  if [[ -z "$color_name" ]]; then
    die "Usage: themer get <color> [--hex|--0x|--rgb|--raw]"
  fi
  
  local current_theme
  current_theme=$(get_current_theme)
  
  if [[ -z "$current_theme" ]]; then
    die "No theme set. Use 'themer set <theme>' first."
  fi
  
  local theme_path
  theme_path=$(get_theme_path "$current_theme") || die "Theme not found: $current_theme"
  
  # Parse theme
  parse_theme "$theme_path"
  get_semantic_mappings
  
  # Normalize color name to uppercase
  color_name="${color_name^^}"
  color_name="${color_name//-/_}"
  
  # Try different variable patterns
  local value=""
  
  # Try THEME_<name> first
  local var="THEME_${color_name}"
  value="${!var:-}"
  
  # Try THEME_BASE<name> if not found
  if [[ -z "$value" ]]; then
    var="THEME_BASE${color_name}"
    value="${!var:-}"
  fi
  
  if [[ -z "$value" ]]; then
    die "Color not found: $color_name"
  fi
  
  # Ensure clean hex
  value="${value#\#}"
  
  # Output in requested format
  case "$format" in
    hex)
      echo "#${value}"
      ;;
    0x)
      echo "0xff${value}"
      ;;
    rgb)
      local r=$((16#${value:0:2}))
      local g=$((16#${value:2:2}))
      local b=$((16#${value:4:2}))
      echo "${r},${g},${b}"
      ;;
    raw)
      echo "${value}"
      ;;
  esac
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_list - List available themes
# ─────────────────────────────────────────────────────────────────────────────

cmd_list() {
  local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
  local current_theme
  current_theme=$(get_current_theme)
  
  if [[ ! -d "$themes_dir" ]]; then
    echo "No themes installed."
    echo "Add themes to: $themes_dir"
    return 0
  fi
  
  local found=0
  shopt -s nullglob
  for theme_file in "${themes_dir}"/*.yaml "${themes_dir}"/*.yml "${themes_dir}"/*.json "${themes_dir}"/*.toml; do
    [[ ! -f "$theme_file" ]] && continue
    
    local name
    name=$(basename "$theme_file")
    name="${name%.*}"
    
    found=1
    
    if [[ "$name" == "$current_theme" ]]; then
      echo "* $name (active)"
    else
      echo "  $name"
    fi
  done
  
  if [[ $found -eq 0 ]]; then
    echo "No themes installed."
    echo "Add themes to: $themes_dir"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_list_formats - List supported output formats
# ─────────────────────────────────────────────────────────────────────────────

cmd_list_formats() {
  load_config
  
  echo "Supported output formats:"
  echo ""
  printf "  %-12s %-35s %s\n" "FORMAT" "DESCRIPTION" "STATUS"
  printf "  %-12s %-35s %s\n" "──────" "───────────" "──────"
  
  local -A descriptions=(
    [shell]="Shell variables (colors.sh)"
    [json]="JSON format (colors.json)"
    [alacritty]="Alacritty terminal (TOML)"
    [kitty]="Kitty terminal (conf)"
    [nvim]="Neovim Lua colorscheme"
    [xresources]="X11 resources"
    [wezterm]="WezTerm terminal (Lua)"
    [tmux]="Tmux status bar theme"
    [css]="CSS custom properties"
  )
  
  for format in shell json alacritty kitty nvim xresources wezterm tmux css; do
    local status="enabled"
    if ! is_output_enabled "$format"; then
      status="disabled"
    fi
    printf "  %-12s %-35s %s\n" "$format" "${descriptions[$format]:-}" "$status"
  done
  
  echo ""
  echo "Configure in: ~/.config/themer/config.toml"
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_env - Print path to sourceable shell file
# ─────────────────────────────────────────────────────────────────────────────

cmd_env() {
  load_config
  
  local colors_file
  colors_file=$(get_output_path "shell")
  
  if [[ ! -f "$colors_file" ]]; then
    die "No theme applied. Run 'themer set <theme>' first."
  fi
  
  echo "$colors_file"
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_preview - Preview current theme colors in terminal
# ─────────────────────────────────────────────────────────────────────────────

cmd_preview() {
  local current_theme
  current_theme=$(get_current_theme)
  
  if [[ -z "$current_theme" ]]; then
    die "No theme set. Use 'themer set <theme>' first."
  fi
  
  local theme_path
  theme_path=$(get_theme_path "$current_theme") || die "Theme not found: $current_theme"
  
  # Parse theme
  parse_theme "$theme_path"
  get_semantic_mappings
  
  echo "Theme: ${THEME_name:-$current_theme}"
  [[ -n "${THEME_VARIANT:-}" ]] && echo "Variant: ${THEME_VARIANT}"
  echo ""
  
  # Background/Foreground
  echo "Core Colors:"
  echo "────────────"
  
  local -a core=("BG:Background" "FG:Foreground" "CURSOR:Cursor")
  for entry in "${core[@]}"; do
    local name="${entry%%:*}"
    local label="${entry#*:}"
    local var="THEME_${name}"
    local value="${!var:-}"
    if [[ -n "$value" ]]; then
      local r=$((16#${value:0:2}))
      local g=$((16#${value:2:2}))
      local b=$((16#${value:4:2}))
      printf "\033[48;2;%d;%d;%dm    \033[0m %s: #%s\n" "$r" "$g" "$b" "$label" "$value"
    fi
  done
  
  echo ""
  echo "Normal Colors (1-8):"
  echo "────────────────────"
  
  local -a normal=("BLACK:Black" "RED:Red" "GREEN:Green" "YELLOW:Yellow" "BLUE:Blue" "MAGENTA:Magenta" "CYAN:Cyan" "WHITE:White")
  for entry in "${normal[@]}"; do
    local name="${entry%%:*}"
    local label="${entry#*:}"
    local var="THEME_${name}"
    local value="${!var:-}"
    if [[ -n "$value" ]]; then
      local r=$((16#${value:0:2}))
      local g=$((16#${value:2:2}))
      local b=$((16#${value:4:2}))
      printf "\033[48;2;%d;%d;%dm    \033[0m %s: #%s\n" "$r" "$g" "$b" "$label" "$value"
    fi
  done
  
  echo ""
  echo "Bright Colors (9-16):"
  echo "─────────────────────"
  
  local -a bright=("BRIGHT_BLACK:Bright Black" "BRIGHT_RED:Bright Red" "BRIGHT_GREEN:Bright Green" "BRIGHT_YELLOW:Bright Yellow" "BRIGHT_BLUE:Bright Blue" "BRIGHT_MAGENTA:Bright Magenta" "BRIGHT_CYAN:Bright Cyan" "BRIGHT_WHITE:Bright White")
  for entry in "${bright[@]}"; do
    local name="${entry%%:*}"
    local label="${entry#*:}"
    local var="THEME_${name}"
    local value="${!var:-}"
    if [[ -n "$value" ]]; then
      local r=$((16#${value:0:2}))
      local g=$((16#${value:2:2}))
      local b=$((16#${value:4:2}))
      printf "\033[48;2;%d;%d;%dm    \033[0m %s: #%s\n" "$r" "$g" "$b" "$label" "$value"
    fi
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# cmd_validate - Validate a theme file
# ─────────────────────────────────────────────────────────────────────────────

cmd_validate() {
  if [[ $# -lt 1 ]]; then
    die "Usage: themer validate <file>"
  fi
  
  local file="$1"
  
  if [[ ! -f "$file" ]]; then
    die "File not found: $file"
  fi
  
  # Try to parse
  parse_theme "$file"
  get_semantic_mappings
  
  # Check required colors (color_01 through color_16 + background + foreground)
  local missing=()
  
  for i in $(seq -w 1 16); do
    local var="THEME_color_${i}"
    if [[ -z "${!var:-}" ]]; then
      missing+=("color_${i}")
    fi
  done
  
  [[ -z "${THEME_background:-}" ]] && missing+=("background")
  [[ -z "${THEME_foreground:-}" ]] && missing+=("foreground")
  
  if [[ ${#missing[@]} -gt 0 ]]; then
    err "Missing required colors: ${missing[*]}"
    exit 1
  fi
  
  echo "Theme is valid!"
  echo "Name: ${THEME_name:-$(basename "${file%.*}")}"
  echo "Format: $(detect_theme_format "$file")"
  [[ -n "${THEME_variant:-}" ]] && echo "Variant: ${THEME_variant}"
  [[ -n "${THEME_author:-}" ]] && echo "Author: ${THEME_author}"
}
