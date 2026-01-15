#!/usr/bin/env bash
#
# themer theme parser
# Parses theme files (YAML, JSON, TOML) into shell variables
# Supports Gogh/terminal format with color_01-16 + background/foreground/cursor
#

[[ -n "${_THEMER_PARSER_LOADED:-}" ]] && return
readonly _THEMER_PARSER_LOADED=1

# ─────────────────────────────────────────────────────────────────────────────
# Theme Parsing
# ─────────────────────────────────────────────────────────────────────────────

#######################################
# Detect theme file format
# Arguments:
#   $1 - Path to theme file
# Outputs:
#   Format string: yaml, json, or toml
#######################################
detect_theme_format() {
  local file="$1"
  local ext="${file##*.}"
  
  case "$ext" in
    yaml|yml) echo "yaml" ;;
    json)     echo "json" ;;
    toml)     echo "toml" ;;
    *)
      # Try to detect from content
      if head -1 "$file" | grep -q "^{"; then
        echo "json"
      elif head -1 "$file" | grep -q "^\["; then
        echo "toml"
      else
        echo "yaml"
      fi
      ;;
  esac
}

#######################################
# Parse YAML theme file
# Supports both Gogh format (color_01-16) and Base16 format (base00-0F)
# Arguments:
#   $1 - Path to theme file
# Outputs:
#   Exports THEME_* variables
#######################################
parse_yaml_theme() {
  local file="$1"
  
  while IFS= read -r line; do
    # Skip YAML document markers
    [[ "$line" =~ ^---[[:space:]]*$ ]] && continue
    [[ "$line" =~ ^\.\.\.[[:space:]]*$ ]] && continue
    
    # Skip comments and empty lines
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ -z "${line// }" ]] && continue
    
    # Extract key and raw value (everything after the colon)
    if [[ "$line" =~ ^[[:space:]]*([a-zA-Z0-9_-]+)[[:space:]]*:[[:space:]]*(.*)$ ]]; then
      local key="${BASH_REMATCH[1]}"
      local raw_value="${BASH_REMATCH[2]}"
      
      # Remove trailing comment (anything after unquoted #)
      # First, check if value is quoted
      local value=""
      if [[ "$raw_value" =~ ^[\"\']([^\"\']*)[\"\'] ]]; then
        # Quoted value - extract just the quoted part
        value="${BASH_REMATCH[1]}"
      else
        # Unquoted value - remove trailing comment
        value="${raw_value%%#*}"
      fi
      
      # Trim whitespace
      value="${value#"${value%%[![:space:]]*}"}"
      value="${value%"${value##*[![:space:]]}"}"
      
      # Remove any remaining quotes
      value="${value#[\"\']}"
      value="${value%[\"\']}"
      
      # Strip # from color values for consistency
      [[ "$value" =~ ^#[0-9a-fA-F]{6}$ ]] && value="${value#\#}"
      
      # Normalize key name (lowercase)
      key="${key,,}"
      key="${key//-/_}"
      
      # Export as THEME_<KEY>
      export "THEME_${key}=${value}"
    fi
  done < "$file"
}

#######################################
# Parse JSON theme file
# Arguments:
#   $1 - Path to theme file
# Outputs:
#   Exports THEME_* variables
#######################################
parse_json_theme() {
  local file="$1"
  
  if ! command -v jq &>/dev/null; then
    die "jq is required to parse JSON themes"
  fi
  
  # Extract all keys and values
  while IFS='=' read -r key value; do
    key="${key,,}"
    key="${key//-/_}"
    # Strip # from colors
    value="${value#\#}"
    export "THEME_${key}=${value}"
  done < <(jq -r 'to_entries | .[] | "\(.key)=\(.value)"' "$file")
}

#######################################
# Parse TOML theme file
# Arguments:
#   $1 - Path to theme file
# Outputs:
#   Exports THEME_* variables
#######################################
parse_toml_theme() {
  local file="$1"
  local current_section=""
  
  while IFS= read -r line; do
    # Skip comments and empty lines
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ -z "${line// }" ]] && continue
    
    # Section header
    if [[ "$line" =~ ^\[([^\]]+)\] ]]; then
      current_section="${BASH_REMATCH[1]}"
      continue
    fi
    
    # Key = value
    if [[ "$line" =~ ^[[:space:]]*([a-zA-Z0-9_-]+)[[:space:]]*=[[:space:]]*[\"\'"]?([^\"\']*)[\"\'"]?[[:space:]]*$ ]]; then
      local key="${BASH_REMATCH[1]}"
      local value="${BASH_REMATCH[2]}"
      
      # Trim and clean value
      value="${value#"${value%%[![:space:]]*}"}"
      value="${value%"${value##*[![:space:]]}"}"
      value="${value#[\"\']}"
      value="${value%[\"\']}"
      value="${value#\#}"
      
      # Normalize key
      key="${key,,}"
      key="${key//-/_}"
      
      export "THEME_${key}=${value}"
    fi
  done < "$file"
}

#######################################
# Parse theme file (auto-detect format)
# Arguments:
#   $1 - Path to theme file
# Outputs:
#   Exports THEME_* variables
#######################################
parse_theme() {
  local file="$1"
  
  if [[ ! -f "$file" ]]; then
    die "Theme file not found: $file"
  fi
  
  local format
  format=$(detect_theme_format "$file")
  
  debug "Parsing theme file: $file (format: $format)"
  
  case "$format" in
    yaml) parse_yaml_theme "$file" ;;
    json) parse_json_theme "$file" ;;
    toml) parse_toml_theme "$file" ;;
    *)    die "Unknown theme format: $format" ;;
  esac
}

#######################################
# Get semantic color mappings
# Maps the Gogh format to semantic names
#
# Gogh format:
#   color_01 - Black (ANSI 0)
#   color_02 - Red (ANSI 1)
#   color_03 - Green (ANSI 2)
#   color_04 - Yellow (ANSI 3)
#   color_05 - Blue (ANSI 4)
#   color_06 - Magenta (ANSI 5)
#   color_07 - Cyan (ANSI 6)
#   color_08 - White (ANSI 7)
#   color_09 - Bright Black (ANSI 8)
#   color_10 - Bright Red (ANSI 9)
#   color_11 - Bright Green (ANSI 10)
#   color_12 - Bright Yellow (ANSI 11)
#   color_13 - Bright Blue (ANSI 12)
#   color_14 - Bright Magenta (ANSI 13)
#   color_15 - Bright Cyan (ANSI 14)
#   color_16 - Bright White (ANSI 15)
#   background - Background color
#   foreground - Foreground color
#   cursor - Cursor color
#######################################
get_semantic_mappings() {
  # Direct mappings from theme file
  export THEME_BG="${THEME_background:-}"
  export THEME_FG="${THEME_foreground:-}"
  export THEME_CURSOR="${THEME_cursor:-${THEME_FG}}"
  
  # ANSI color mappings
  export THEME_BLACK="${THEME_color_01:-}"
  export THEME_RED="${THEME_color_02:-}"
  export THEME_GREEN="${THEME_color_03:-}"
  export THEME_YELLOW="${THEME_color_04:-}"
  export THEME_BLUE="${THEME_color_05:-}"
  export THEME_MAGENTA="${THEME_color_06:-}"
  export THEME_CYAN="${THEME_color_07:-}"
  export THEME_WHITE="${THEME_color_08:-}"
  
  # Bright colors
  export THEME_BRIGHT_BLACK="${THEME_color_09:-}"
  export THEME_BRIGHT_RED="${THEME_color_10:-}"
  export THEME_BRIGHT_GREEN="${THEME_color_11:-}"
  export THEME_BRIGHT_YELLOW="${THEME_color_12:-}"
  export THEME_BRIGHT_BLUE="${THEME_color_13:-}"
  export THEME_BRIGHT_MAGENTA="${THEME_color_14:-}"
  export THEME_BRIGHT_CYAN="${THEME_color_15:-}"
  export THEME_BRIGHT_WHITE="${THEME_color_16:-}"
  
  # Common aliases
  export THEME_ACCENT="${THEME_BLUE:-}"
  export THEME_ERROR="${THEME_RED:-}"
  export THEME_WARNING="${THEME_YELLOW:-}"
  export THEME_SUCCESS="${THEME_GREEN:-}"
  export THEME_INFO="${THEME_CYAN:-}"
  
  # For lighter/darker backgrounds (estimate from available colors)
  export THEME_BG_LIGHT="${THEME_BRIGHT_BLACK:-${THEME_BLACK:-}}"
  export THEME_BG_SELECTION="${THEME_BRIGHT_BLACK:-}"
  export THEME_COMMENTS="${THEME_BRIGHT_BLACK:-}"
  export THEME_FG_DARK="${THEME_WHITE:-}"
  export THEME_FG_LIGHT="${THEME_BRIGHT_WHITE:-}"
  
  # Metadata
  export THEME_VARIANT="${THEME_variant:-}"
  export THEME_AUTHOR="${THEME_author:-}"
}
