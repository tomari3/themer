#!/usr/bin/env bash
#
# themer configuration management
# Parses TOML config and manages settings
#

[[ -n "${_THEMER_CONFIG_LOADED:-}" ]] && return
readonly _THEMER_CONFIG_LOADED=1

# ─────────────────────────────────────────────────────────────────────────────
# Default Configuration
# ─────────────────────────────────────────────────────────────────────────────

# Associative arrays for config
declare -gA THEMER_CONFIG_OUTPUTS
declare -gA THEMER_CONFIG_HOOKS
declare -gA THEMER_CONFIG_PATHS

# Default enabled outputs
THEMER_CONFIG_OUTPUTS=(
  [shell]=1
  [json]=1
  [alacritty]=1
  [kitty]=1
  [nvim]=1
  [xresources]=1
  [wezterm]=1
  [tmux]=1
  [css]=1
)

# Default output paths (empty means use generated dir)
THEMER_CONFIG_PATHS=()

# Default hooks (empty)
THEMER_CONFIG_HOOKS=()

# ─────────────────────────────────────────────────────────────────────────────
# TOML Parser (Simple Implementation)
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Parse TOML config file
# Arguments:
#   $1 - Path to config file
# Globals:
#   Sets THEMER_CONFIG_* arrays
#######################################
parse_config() {
  local config_file="$1"
  
  [[ ! -f "$config_file" ]] && return 0
  
  local current_section=""
  local current_subsection=""
  
  while IFS= read -r line || [[ -n "$line" ]]; do
    # Remove leading/trailing whitespace
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    
    # Skip empty lines and comments
    [[ -z "$line" ]] && continue
    [[ "$line" =~ ^# ]] && continue
    
    # Section header [section] or [section.subsection]
    if [[ "$line" =~ ^\[([^\]]+)\]$ ]]; then
      local full_section="${BASH_REMATCH[1]}"
      if [[ "$full_section" =~ \. ]]; then
        current_section="${full_section%%.*}"
        current_subsection="${full_section#*.}"
      else
        current_section="$full_section"
        current_subsection=""
      fi
      continue
    fi
    
    # Key = value
    if [[ "$line" =~ ^([a-zA-Z0-9_-]+)[[:space:]]*=[[:space:]]*(.+)$ ]]; then
      local key="${BASH_REMATCH[1]}"
      local value="${BASH_REMATCH[2]}"
      
      # Clean value (remove quotes, trim)
      value="${value#\"}"
      value="${value%\"}"
      value="${value#\'}"
      value="${value%\'}"
      value="${value#"${value%%[![:space:]]*}"}"
      value="${value%"${value##*[![:space:]]}"}"
      
      # Handle based on section
      case "$current_section" in
        outputs)
          if [[ -n "$current_subsection" ]]; then
            # [outputs.alacritty] path = "..." or reload = "..."
            case "$key" in
              path)
                THEMER_CONFIG_PATHS["$current_subsection"]="$value"
                ;;
              reload)
                THEMER_CONFIG_HOOKS["$current_subsection"]="$value"
                ;;
              enabled)
                if [[ "$value" == "true" || "$value" == "1" ]]; then
                  THEMER_CONFIG_OUTPUTS["$current_subsection"]=1
                else
                  THEMER_CONFIG_OUTPUTS["$current_subsection"]=0
                fi
                ;;
            esac
          else
            # [outputs] enabled = ["shell", "json", ...]
            if [[ "$key" == "enabled" ]]; then
              # Parse array - reset all to 0, then enable listed ones
              for k in "${!THEMER_CONFIG_OUTPUTS[@]}"; do
                THEMER_CONFIG_OUTPUTS[$k]=0
              done
              # Extract items from array syntax
              value="${value#\[}"
              value="${value%\]}"
              IFS=',' read -ra items <<< "$value"
              for item in "${items[@]}"; do
                item="${item#"${item%%[![:space:]]*}"}"
                item="${item%"${item##*[![:space:]]}"}"
                item="${item#\"}"
                item="${item%\"}"
                THEMER_CONFIG_OUTPUTS["$item"]=1
              done
            fi
          fi
          ;;
        hooks)
          # [hooks] sketchybar = "sketchybar --reload"
          THEMER_CONFIG_HOOKS["$key"]="$value"
          ;;
        themer)
          # [themer] default_theme = "..."
          case "$key" in
            default_theme)
              export THEMER_DEFAULT_THEME="$value"
              ;;
          esac
          ;;
      esac
    fi
  done < "$config_file"
}

#######################################
# Load configuration from default location
#######################################
load_config() {
  local config_file="${THEMER_CONFIG_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/themer/config.toml}"
  
  if [[ -f "$config_file" ]]; then
    debug "Loading config from: $config_file"
    parse_config "$config_file"
  fi
}

#######################################
# Get output path for a generator
# Arguments:
#   $1 - Generator name
# Outputs:
#   Path to output file
#######################################
get_output_path() {
  local name="$1"
  local generated_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/generated"
  
  # Check if custom path is configured
  if [[ -n "${THEMER_CONFIG_PATHS[$name]:-}" ]]; then
    local path="${THEMER_CONFIG_PATHS[$name]}"
    # Expand ~ and environment variables
    path="${path/#\~/$HOME}"
    path=$(eval echo "$path")
    echo "$path"
  else
    # Use default path in generated dir
    case "$name" in
      shell)      echo "${generated_dir}/colors.sh" ;;
      json)       echo "${generated_dir}/colors.json" ;;
      alacritty)  echo "${generated_dir}/alacritty.toml" ;;
      kitty)      echo "${generated_dir}/kitty.conf" ;;
      nvim)       echo "${generated_dir}/nvim.lua" ;;
      xresources) echo "${generated_dir}/xresources" ;;
      wezterm)    echo "${generated_dir}/wezterm.lua" ;;
      tmux)       echo "${generated_dir}/tmux.conf" ;;
      css)        echo "${generated_dir}/colors.css" ;;
      *)          echo "${generated_dir}/${name}" ;;
    esac
  fi
}

#######################################
# Check if an output is enabled
# Arguments:
#   $1 - Generator name
# Returns:
#   0 if enabled, 1 if disabled
#######################################
is_output_enabled() {
  local name="$1"
  [[ "${THEMER_CONFIG_OUTPUTS[$name]:-1}" -eq 1 ]]
}

#######################################
# Get reload hook for an output
# Arguments:
#   $1 - Output/hook name
# Outputs:
#   Hook command or empty
#######################################
get_hook() {
  local name="$1"
  echo "${THEMER_CONFIG_HOOKS[$name]:-}"
}

#######################################
# Run all configured hooks
#######################################
run_all_hooks() {
  local hook_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/hooks"
  
  # Source colors for hook scripts
  local colors_file
  colors_file=$(get_output_path "shell")
  [[ -f "$colors_file" ]] && source "$colors_file"
  
  # Run inline hooks from config
  for name in "${!THEMER_CONFIG_HOOKS[@]}"; do
    local cmd="${THEMER_CONFIG_HOOKS[$name]}"
    if [[ -n "$cmd" ]]; then
      debug "Running hook [$name]: $cmd"
      eval "$cmd" 2>/dev/null || err "Hook failed: $name"
    fi
  done
  
  # Run hook scripts from directory
  if [[ -d "$hook_dir" ]]; then
    for hook in "${hook_dir}"/*.sh; do
      if [[ -x "$hook" ]]; then
        debug "Running hook script: $(basename "$hook")"
        "$hook" 2>/dev/null || err "Hook script failed: $(basename "$hook")"
      fi
    done
  fi
}

#######################################
# Generate default config file
# Arguments:
#   $1 - Output path (optional)
#######################################
generate_default_config() {
  local output="${1:-${XDG_CONFIG_HOME:-$HOME/.config}/themer/config.toml}"
  
  cat > "$output" << 'EOF'
# themer configuration
# See: man themer

[themer]
# Default theme to use if none is set
# default_theme = "tokyo-night"

[outputs]
# Which outputs to generate (comment out to disable)
# enabled = ["shell", "json", "alacritty", "kitty", "nvim", "xresources", "wezterm", "tmux", "css"]

# Per-output configuration
# You can set custom paths and reload commands

[outputs.alacritty]
# path = "~/.config/alacritty/theme.toml"
# reload = "touch ~/.config/alacritty/alacritty.toml"

[outputs.kitty]
# path = "~/.config/kitty/theme.conf"
# reload = "kill -SIGUSR1 $(pgrep kitty)"

[outputs.nvim]
# path = "~/.config/nvim/lua/theme/colors.lua"

[outputs.wezterm]
# path = "~/.config/wezterm/colors.lua"

[outputs.tmux]
# path = "~/.config/tmux/theme.conf"
# reload = "tmux source-file ~/.config/tmux/tmux.conf"

# Application reload hooks
# These run after theme changes

[hooks]
# sketchybar = "sketchybar --reload"
# polybar = "polybar-msg cmd restart"
# dunst = "killall dunst; dunst &"
# xrdb = "xrdb -merge ~/.config/themer/generated/xresources"
EOF

  echo "$output"
}

#######################################
# Initialize config command
#######################################
cmd_init() {
  local force=0
  
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -f|--force) force=1; shift ;;
      -h|--help)
        echo "Usage: themer init [-f|--force]"
        echo ""
        echo "Initialize themer configuration."
        echo ""
        echo "Options:"
        echo "  -f, --force    Overwrite existing config"
        exit 0
        ;;
      *) die "Unknown option: $1" ;;
    esac
  done
  
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer"
  local config_file="${config_dir}/config.toml"
  
  # Create directories
  mkdir -p "${config_dir}/themes"
  mkdir -p "${config_dir}/generated"
  mkdir -p "${config_dir}/hooks"
  
  # Generate config if not exists or force
  if [[ ! -f "$config_file" ]] || [[ $force -eq 1 ]]; then
    generate_default_config "$config_file"
    info "Created config: $config_file"
  else
    info "Config already exists: $config_file"
    info "Use --force to overwrite"
  fi
  
  # Copy default themes if themes dir is empty
  local themes_dir="${config_dir}/themes"
  if [[ -z "$(ls -A "$themes_dir" 2>/dev/null)" ]]; then
    # Check for bundled themes
    local share_dir="/usr/local/share/themer/themes"
    if [[ -d "$share_dir" ]]; then
      cp "$share_dir"/*.yaml "$themes_dir/" 2>/dev/null || true
      info "Copied default themes to: $themes_dir"
    fi
  fi
  
  info "Initialization complete!"
  echo ""
  echo "Next steps:"
  echo "  1. Add themes to: $themes_dir"
  echo "  2. Edit config:   $config_file"
  echo "  3. Set a theme:   themer set <theme-name>"
  echo "  4. Shell integration: source \"\$(themer env)\""
}
