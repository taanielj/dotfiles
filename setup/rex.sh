#!/usr/bin/env bash

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$REPO_ROOT/setup/utils.sh"

REX_HOME="$HOME/.config/rex"
# rexweb/ stays out: install_rexweb writes it with this machine's paths.
REX_FILES=(init.lua config themes)
REX_THEME="$REPO_ROOT/rex/themes/catppuccin-macchiato-dotfiles"

# Browser panes, which init.lua loads (github.com/acoyfellow/rexweb). Built from
# source: a built RexWeb.app is signed only for the Mac that built it.
REXWEB_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/rexweb"

# Mac app settings, which init.lua can't set yet (rex.set only knows resume rules).
# Unfocused panes undimmed, the focused pane's edge fully highlighted. A value
# past a setting's range is clamped to its end.
REX_APP_SETTINGS=(
    "client.setting.interface.inactive_panes.content_opacity value=1000"
    "client.setting.interface.inactive_panes.surface_opacity value=1000"
    "client.setting.interface.active_panes.active_border value=true"
    "client.setting.interface.active_panes.active_border_opacity value=1000"
)

main_rex() {
    install_cask rex-app || return 1
    local file
    for file in "${REX_FILES[@]}"; do
        link_file "$REPO_ROOT/rex/$file" "$REX_HOME/$file"
    done
    install_rexweb
    rex config reload &>/dev/null || true
    configure_rex_app
}

install_rexweb() {
    if [[ -d "$REXWEB_DIR/.git" ]]; then
        local before
        before=$(git -C "$REXWEB_DIR" rev-parse HEAD)
        git -C "$REXWEB_DIR" pull --ff-only &>/dev/null || warn "Could not update rexweb."
        # A rebuild restarts RexWeb and blanks open browser panes, so only on change
        if [[ "$(git -C "$REXWEB_DIR" rev-parse HEAD)" == "$before" ]] && command -v rexweb &>/dev/null; then
            log "✅ rexweb is up to date"
            return 0
        fi
    else
        run_quiet "Cloning rexweb" git clone https://github.com/acoyfellow/rexweb "$REXWEB_DIR"
    fi
    # Our init.lua already requires rexweb, so the installer leaves it alone.
    run_quiet "Building and installing rexweb" "$REXWEB_DIR/install.sh"
}

configure_rex_app() {
    local setting
    for setting in "${REX_APP_SETTINGS[@]}"; do
        # shellcheck disable=SC2086 # action name and its KEY=VALUE args
        if ! rex do $setting &>/dev/null; then
            warn "Could not apply Rex app settings; open the Rex app and rerun setup/rex.sh."
            return 0
        fi
    done
    # Imports the theme and selects it
    rex do client.theme.import path="$REX_THEME" &>/dev/null ||
        warn "Could not import the Rex theme $REX_THEME."
    success "Rex app settings applied."
}

teardown_rex() {
    log "Removing Rex configuration..."
    local file setting
    for file in "${REX_FILES[@]}"; do
        unlink_file "$REPO_ROOT/rex/$file" "$REX_HOME/$file"
    done
    for setting in "${REX_APP_SETTINGS[@]}"; do
        rex do "${setting%% *}" reset=true &>/dev/null || true
    done
    if [[ -x "$REXWEB_DIR/uninstall.sh" ]]; then
        "$REXWEB_DIR/uninstall.sh" || warn "rexweb uninstall did not complete."
        rm -rf "$REXWEB_DIR"
    fi
    uninstall_cask rex-app
    success "Rex configuration removed."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    set -e
    main_rex "$@"
fi
