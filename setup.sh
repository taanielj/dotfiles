#!/usr/bin/env bash

set -e
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

source "$REPO_ROOT/setup/utils.sh"

# system.sh installs packages that the other scripts need.
SETUP_SCRIPTS=(
    "$REPO_ROOT/setup/system.sh"
    "$REPO_ROOT/setup/git.sh"
    "$REPO_ROOT/setup/zsh.sh"
    "$REPO_ROOT/setup/tmux.sh"
    "$REPO_ROOT/setup/herdr.sh"
    "$REPO_ROOT/setup/mise.sh"
    "$REPO_ROOT/setup/nvim.sh"
    "$REPO_ROOT/setup/cargo.sh"
    "$REPO_ROOT/setup/lazygit.sh"
    "$REPO_ROOT/setup/bat.sh"
)
[[ "$OSTYPE" == "darwin"* ]] && SETUP_SCRIPTS+=("$REPO_ROOT/setup/kitty.sh" "$REPO_ROOT/setup/ghostty.sh" "$REPO_ROOT/setup/wezterm.sh" "$REPO_ROOT/setup/karabiner.sh" "$REPO_ROOT/setup/hammerspoon.sh" "$REPO_ROOT/setup/rex.sh")
[[ "$OSTYPE" != "darwin"* ]] && SETUP_SCRIPTS+=("$REPO_ROOT/setup/clipboard.sh")
[[ "$OSTYPE" == "linux-gnu"* ]] && SETUP_SCRIPTS+=("$REPO_ROOT/setup/superfile.sh")
[[ -n "$WSL_DISTRO_NAME" ]] && SETUP_SCRIPTS+=("$REPO_ROOT/setup/win32yank.sh")
# "All" asks which of these to install, since few people want four terminals
TERMINALS=(kitty ghostty wezterm rex)

show_help() {
    cat <<EOF
Usage: setup.sh [OPTIONS]

Sets up (or tears down) the [taanielj/dotfiles] environment.

With no options, launches an interactive menu to choose what to run.

Options:
  --teardown        Tear down all components (reverse of setup, keeps system packages)
  --remove-cargo    During teardown, also remove cargo itself
  -h, --help        Show this help and exit
EOF
}

parse_args() {
    MODE="setup"
    remove_cargo=false

    for arg in "$@"; do
        case "$arg" in
        --teardown) MODE="teardown" ;;
        --remove-cargo) remove_cargo=true ;;
        -h | --help)
            show_help
            exit 0
            ;;
        *)
            error "Unknown option: $arg"
            echo ""
            show_help
            exit 1
            ;;
        esac
    done
}

show_banner() {
    divider
    if [[ "$MODE" == "teardown" ]]; then
        title "Starting [taanielj/dotfiles] tear-down"
    else
        title "Welcome to [taanielj/dotfiles] setup"
    fi
    divider
    echo ""

    if [[ "$MODE" == "setup" ]]; then
        OS_NAME="Unknown"
        case "$OSTYPE" in
        darwin*) OS_NAME="macOS" ;;
        linux-gnu*) OS_NAME="Linux" ;;
        linux-android*) OS_NAME="Termux/Android" ;;
        esac

        log "Detected platform: $OS_NAME"
        echo ""
        log "This setup will install and configure:"
        log "  • System packages (git, zsh, tmux, fzf, etc.)"
        log "  • Shell configuration (zsh with custom config)"
        log "  • Terminal multiplexer (tmux with plugins)"
        log "  • Version manager (mise with language runtimes)"
        log "  • Text editor (neovim with plugins)"
        log "  • Rust tools (cargo packages like eza, ripgrep, bat)"
        log "  • Git TUI (lazygit)"
        log "  • Terminal workspace manager (herdr, and the Herdr app on macOS)"
        [[ "$OSTYPE" == "darwin"* ]] && log "  • Terminal emulators of your choice (kitty, ghostty, wezterm, Rex), Karabiner-Elements and Hammerspoon"
        [[ "$OSTYPE" != "darwin"* ]] && log "  • Clipboard shims (pbcopy, pbpaste)"
        [[ -n "$WSL_DISTRO_NAME" ]] && log "  • Windows clipboard tool (win32yank)"
        echo ""
        show_heads_up
    fi
}

show_heads_up() {
    title "Heads-up: these are opinionated dotfiles"
    echo ""
    log "In zsh, after setup:"
    log "  • cat, less and more run bat, and '<command> --help' output is piped through bat"
    log "  • ls and tree run eza, vim runs nvim, x exits the shell"
    log "  • CORRECT is on: zsh offers to fix a mistyped command before running it"
    log "  • OMZ's git plugin adds its aliases (gst, gco, gp, ...)"
    log "Elsewhere:"
    log "  • git gets global defaults (pull.rebase, rerere, zdiff3 conflicts, ...) for keys you have not set"
    log "  • An existing config is moved to <file>.backup.<epoch> and comes back on teardown"
    log "  • Machine-local shell config goes in ~/.zshrc.local, which stays out of the repo"
    echo ""
}

# Drops the terminals left unpicked from selected_files
pick_terminals() {
    local picked file name kept=()
    log "Choose terminal emulators to install (TAB for several, ESC for none):"
    picked=$(interactive_multi_choice "Terminals: " "${TERMINALS[@]}")
    for file in "${selected_files[@]}"; do
        name=$(basename "$file" .sh)
        [[ " ${TERMINALS[*]} " == *" $name "* ]] && ! grep -qx "$name" <<<"$picked" && continue
        kept+=("$file")
    done
    selected_files=("${kept[@]}")
}

teardown_scripts() {
    local scripts=()
    for ((i=${#SETUP_SCRIPTS[@]}-1; i>=0; i--)); do
        # Other programs may use system.sh's packages
        [[ "$(basename "${SETUP_SCRIPTS[$i]}" .sh)" == "system" ]] && continue
        scripts+=("${SETUP_SCRIPTS[$i]}")
    done
    files=("${scripts[@]}")
}

select_scripts() {
    log "Choose setup mode:"
    mode=$(interactive_choice "Mode: " "System only" "All" "Custom" "Teardown" "Exit")

    case "$mode" in
    "Exit" | "")
        log "Exiting setup."
        exit 0
        ;;
    "Teardown")
        MODE="teardown"
        ;;
    "System only")
        log "Running system setup only..."
        selected_files=("$REPO_ROOT/setup/system.sh")
        ;;
    "All")
        log "Running all setup scripts..."
        selected_files=("${SETUP_SCRIPTS[@]}")
        if [[ "$OSTYPE" == "darwin"* ]]; then pick_terminals; fi
        ;;
    "Custom")
        log "Select which setup scripts to run:"
        display_names=()
        for file in "${SETUP_SCRIPTS[@]}"; do
            display_names+=("$(basename "$file" .sh)")
        done

        selected_names=$(interactive_multi_choice "Select scripts: " "${display_names[@]}")

        if [[ -z "$selected_names" ]]; then
            warn "No scripts selected. Exiting."
            exit 0
        fi

        selected_files=()
        while IFS= read -r name; do
            for file in "${SETUP_SCRIPTS[@]}"; do
                [[ "$(basename "$file" .sh)" == "$name" ]] && selected_files+=("$file")
            done
        done <<<"$selected_names"
        ;;
    esac
}

run_setup() {
    for file in "${selected_files[@]}"; do
        divider
        title "Running [$(basename "$file" .sh)] setup script"
        divider
        echo ""
        # A Homebrew installed by system.sh is not on this shell's PATH yet
        load_brew
        # A separate bash -e keeps errexit on inside the component, which a || list would turn off
        bash -ec 'source "$1" && "main_$2"' _ "$file" "$(basename "$file" .sh)" ||
            warn "[$(basename "$file" .sh)] setup did not complete; continuing."
        echo ""
    done
}

run_teardown() {
    for file in "${files[@]}"; do
        divider
        title "Running [$(basename "$file" .sh)] tear-down script"
        divider
        echo ""
        local args=()
        [[ "$(basename "$file" .sh)" == cargo && "$remove_cargo" == true ]] && args=(--remove-cargo)
        bash -ec 'source "$1" && "teardown_$2" "${@:3}"' _ "$file" "$(basename "$file" .sh)" "${args[@]}" ||
            warn "[$(basename "$file" .sh)] teardown did not complete; continuing."
        echo ""
    done
}

main() {
    parse_args "$@"

    show_banner

    [[ "$MODE" != "teardown" ]] && select_scripts

    if [[ "$MODE" == "teardown" ]]; then
        teardown_scripts
        run_teardown
    else
        run_setup
    fi
}

main "$@"
