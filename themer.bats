#!/usr/bin/env bats

# Setup
setup() {
  export PATH="${BATS_TEST_DIRNAME}/../bin:$PATH"
  export HOME="${BATS_TEST_TMPDIR}"
  export XDG_CONFIG_HOME="${BATS_TEST_TMPDIR}/.config"
  
  # Create test theme
  mkdir -p "${XDG_CONFIG_HOME}/themer/themes"
  cat > "${XDG_CONFIG_HOME}/themer/themes/test-theme.yaml" << 'EOF'
scheme: "Test Theme"
author: "Test"
base00: "111111"
base01: "222222"
base02: "333333"
base03: "444444"
base04: "555555"
base05: "aaaaaa"
base06: "bbbbbb"
base07: "cccccc"
base08: "ff0000"
base09: "ff8800"
base0A: "ffff00"
base0B: "00ff00"
base0C: "00ffff"
base0D: "0000ff"
base0E: "ff00ff"
base0F: "884400"
EOF
}

# Tests

@test "themer --version shows version" {
  run themer --version
  [ "$status" -eq 0 ]
  [[ "$output" =~ ^themer\ [0-9]+\.[0-9]+\.[0-9]+$ ]]
}

@test "themer --help shows usage" {
  run themer --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "USAGE:" ]]
}

@test "themer list shows available themes" {
  run themer list
  [ "$status" -eq 0 ]
  [[ "$output" =~ "test-theme" ]]
}

@test "themer set changes theme" {
  run themer set test-theme
  [ "$status" -eq 0 ]
  
  # Check current file
  [ -f "${XDG_CONFIG_HOME}/themer/current" ]
  [ "$(cat "${XDG_CONFIG_HOME}/themer/current")" = "test-theme" ]
}

@test "themer apply generates files" {
  themer set test-theme
  
  [ -f "${XDG_CONFIG_HOME}/themer/generated/colors.sh" ]
  [ -f "${XDG_CONFIG_HOME}/themer/generated/alacritty.toml" ]
  [ -f "${XDG_CONFIG_HOME}/themer/generated/kitty.conf" ]
  [ -f "${XDG_CONFIG_HOME}/themer/generated/nvim.lua" ]
  [ -f "${XDG_CONFIG_HOME}/themer/generated/wezterm.lua" ]
  [ -f "${XDG_CONFIG_HOME}/themer/generated/tmux.conf" ]
  [ -f "${XDG_CONFIG_HOME}/themer/generated/colors.css" ]
}

@test "themer get returns color" {
  themer set test-theme
  
  run themer get bg
  [ "$status" -eq 0 ]
  [ "$output" = "#111111" ]
}

@test "themer get --0x returns correct format" {
  themer set test-theme
  
  run themer get bg --0x
  [ "$status" -eq 0 ]
  [ "$output" = "0xff111111" ]
}

@test "themer get --rgb returns correct format" {
  themer set test-theme
  
  run themer get red --rgb
  [ "$status" -eq 0 ]
  [ "$output" = "255,0,0" ]
}

@test "themer env returns path" {
  themer set test-theme
  
  run themer env
  [ "$status" -eq 0 ]
  [ -f "$output" ]
}

@test "generated colors.sh is sourceable" {
  themer set test-theme
  
  source "$(themer env)"
  [ "$THEMER_BG" = "#111111" ]
  [ "$THEMER_FG" = "#aaaaaa" ]
  [ "$THEMER_RED" = "#ff0000" ]
}

@test "themer validate accepts valid theme" {
  run themer validate "${XDG_CONFIG_HOME}/themer/themes/test-theme.yaml"
  [ "$status" -eq 0 ]
  [[ "$output" =~ "valid" ]]
}

@test "themer list-formats shows formats" {
  run themer list-formats
  [ "$status" -eq 0 ]
  [[ "$output" =~ "alacritty" ]]
  [[ "$output" =~ "kitty" ]]
  [[ "$output" =~ "nvim" ]]
  [[ "$output" =~ "wezterm" ]]
  [[ "$output" =~ "tmux" ]]
  [[ "$output" =~ "css" ]]
}

@test "themer fails gracefully with no theme set" {
  run themer get bg
  [ "$status" -ne 0 ]
}

@test "themer fails gracefully with invalid theme" {
  run themer set nonexistent-theme
  [ "$status" -ne 0 ]
}

@test "themer init creates config" {
  run themer init
  [ "$status" -eq 0 ]
  [ -f "${XDG_CONFIG_HOME}/themer/config.toml" ]
}

@test "themer import --help shows usage" {
  run themer import --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "pywal" ]]
  [[ "$output" =~ "iterm" ]]
}

@test "themer import pywal format" {
  # Create pywal test file
  cat > "${BATS_TEST_TMPDIR}/pywal-colors" << 'EOF'
#282828
#cc241d
#98971a
#d79921
#458588
#b16286
#689d6a
#a89984
#928374
#fb4934
#b8bb26
#fabd2f
#83a598
#d3869b
#8ec07c
#ebdbb2
EOF
  
  run themer import -f pywal -n test-pywal "${BATS_TEST_TMPDIR}/pywal-colors"
  [ "$status" -eq 0 ]
  [ -f "${XDG_CONFIG_HOME}/themer/themes/test-pywal.yaml" ]
}
