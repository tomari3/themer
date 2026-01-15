#!/usr/bin/env bash
#
# themer core library
# Provides: logging, config management, color utilities, directory init
#

# Prevent double-sourcing
[[ -n "${_THEMER_CORE_LOADED:-}" ]] && return
readonly _THEMER_CORE_LOADED=1

# shellcheck disable=SC2034
readonly THEMER_GENERATED_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/themer/generated"
readonly THEMER_THEMES_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
readonly THEMER_HOOKS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/themer/hooks"

# ─────────────────────────────────────────────────────────────────────────────
# Logging Functions
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Print error message to stderr
# Arguments:
#   Message string
# Outputs:
#   Formatted error to stderr
#######################################
err() {
  echo "[themer] ERROR: $*" >&2
}

#######################################
# Print error message and exit
# Arguments:
#   $1 - Message string
#   $2 - Exit code (optional, default 1)
#######################################
die() {
  err "$1"
  exit "${2:-1}"
}

#######################################
# Print info message (respects quiet mode)
# Arguments:
#   Message string
# Outputs:
#   Message to stderr if not quiet
#######################################
info() {
  [[ "${THEMER_QUIET:-0}" -eq 1 ]] && return
  echo "[themer] $*" >&2
}

#######################################
# Print debug message (only in verbose mode)
# Arguments:
#   Message string
# Outputs:
#   Message to stderr if verbose
#######################################
debug() {
  if [[ "${THEMER_VERBOSE:-0}" -eq 1 ]]; then
    echo "[themer:debug] $*" >&2
  fi
  return 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Directory Initialization
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Initialize themer directories
# Globals:
#   CONFIG_DIR, DATA_DIR, CACHE_DIR
# Arguments:
#   None
#######################################
init_directories() {
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer"
  
  mkdir -p "${config_dir}/themes"
  mkdir -p "${config_dir}/generated"
  mkdir -p "${config_dir}/hooks"
  mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/themer"
  mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/themer"
}

# ─────────────────────────────────────────────────────────────────────────────
# Dependency Checking
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Check if required commands are available
# Arguments:
#   None
# Returns:
#   0 if all present, 1 if missing
#######################################
check_dependencies() {
  local missing=()
  
  if ! command -v jq &>/dev/null; then
    missing+=("jq")
  fi
  
  if [[ ${#missing[@]} -gt 0 ]]; then
    err "Missing required dependencies: ${missing[*]}"
    echo "" >&2
    echo "Install with:" >&2
    if [[ "$(uname)" == "Darwin" ]]; then
      echo "  brew install ${missing[*]}" >&2
    else
      echo "  apt install ${missing[*]}" >&2
    fi
    return 1
  fi
  
  return 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Configuration Management
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Get the current theme name
# Reads from config or returns default
# Globals:
#   THEMER_THEME_OVERRIDE
# Arguments:
#   None
# Outputs:
#   Theme name to stdout
#######################################
get_current_theme() {
  # Override takes precedence
  if [[ -n "${THEMER_THEME_OVERRIDE:-}" ]]; then
    echo "$THEMER_THEME_OVERRIDE"
    return
  fi
  
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer"
  local current_file="${config_dir}/current"
  
  if [[ -f "$current_file" ]]; then
    cat "$current_file"
  else
    echo ""
  fi
}

#######################################
# Set the current theme
# Arguments:
#   $1 - Theme name
#######################################
set_current_theme() {
  local theme="$1"
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer"
  
  echo "$theme" > "${config_dir}/current"
}

#######################################
# Get path to theme file
# Arguments:
#   $1 - Theme name
# Outputs:
#   Path to theme file, or empty if not found
#######################################
get_theme_path() {
  local theme="$1"
  local themes_dir="${XDG_CONFIG_HOME:-$HOME/.config}/themer/themes"
  
  # Check for various extensions
  for ext in yaml yml json toml; do
    local path="${themes_dir}/${theme}.${ext}"
    if [[ -f "$path" ]]; then
      echo "$path"
      return 0
    fi
  done
  
  # Check if it's already a full path
  if [[ -f "$theme" ]]; then
    echo "$theme"
    return 0
  fi
  
  return 1
}

# ─────────────────────────────────────────────────────────────────────────────
# Color Utilities
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Convert hex color to 0xAARRGGBB format (for macOS APIs)
# Arguments:
#   $1 - Hex color (with or without #)
#   $2 - Alpha value (optional, default ff)
# Outputs:
#   0xAARRGGBB formatted color
#######################################
hex_to_0x() {
  local hex="${1#\#}"
  local alpha="${2:-ff}"
  echo "0x${alpha}${hex}"
}

#######################################
# Convert hex color to RGB values
# Arguments:
#   $1 - Hex color (with or without #)
# Outputs:
#   R,G,B formatted string
#######################################
hex_to_rgb() {
  local hex="${1#\#}"
  local r=$((16#${hex:0:2}))
  local g=$((16#${hex:2:2}))
  local b=$((16#${hex:4:2}))
  echo "${r},${g},${b}"
}

#######################################
# Strip # from hex color
# Arguments:
#   $1 - Hex color
# Outputs:
#   Hex without #
#######################################
hex_strip() {
  echo "${1#\#}"
}

# ─────────────────────────────────────────────────────────────────────────────
# Subcommand Implementations
# ─────────────────────────────────────────────────────────────────────────────

# Source subcommand files
_source_subcommands() {
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  
  # Source config management
  if [[ -f "${script_dir}/config.sh" ]]; then
    # shellcheck source=/dev/null
    source "${script_dir}/config.sh"
  fi
  
  # Source import/export
  if [[ -f "${script_dir}/import.sh" ]]; then
    # shellcheck source=/dev/null
    source "${script_dir}/import.sh"
  fi
  
  # Source all command implementations
  if [[ -f "${script_dir}/cmd_all.sh" ]]; then
    # shellcheck source=/dev/null
    source "${script_dir}/cmd_all.sh"
  fi
}

_source_subcommands
