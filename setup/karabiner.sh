#!/usr/bin/env bash

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$REPO_ROOT/setup/utils.sh"

main_karabiner() {
    configure_karabiner
}

configure_karabiner() {
    log "Configuring Karabiner-Elements..."

    # Without brew the config is still linked for a hand-installed Karabiner.
    if command -v brew &>/dev/null; then
        install_cask karabiner-elements
    fi
    # Karabiner replaces a linked karabiner.json with a regular file on every save.
    # Its docs recommend linking the whole directory instead.
    link_file "$REPO_ROOT/karabiner" "$HOME/.config/karabiner"
    success "Karabiner-Elements configuration linked."
}

teardown_karabiner() {
    log "Removing Karabiner-Elements configuration..."

    unlink_file "$REPO_ROOT/karabiner" "$HOME/.config/karabiner"
    success "Karabiner-Elements configuration removed."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    set -e
    main_karabiner "$@"
fi
