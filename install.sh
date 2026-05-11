#!/usr/bin/env bash

# gitman — Installation Script
# This script installs gitman and its dependencies.

set -e

# ─────────────────────────────────────────────
# COLORS & FORMATTING
# ─────────────────────────────────────────────

if command -v tput >/dev/null 2>&1; then
    BOLD=$(tput bold)
    BLUE=$(tput setaf 4)
    GREEN=$(tput setaf 2)
    YELLOW=$(tput setaf 3)
    RED=$(tput setaf 1)
    RESET=$(tput sgr0)
else
    BOLD=""
    BLUE=""
    GREEN=""
    YELLOW=""
    RED=""
    RESET=""
fi

info()    { echo -e "${BLUE}${BOLD}info${RESET}  $1"; }
success() { echo -e "${GREEN}${BOLD}success${RESET} $1"; }
warn()    { echo -e "${YELLOW}${BOLD}warn${RESET}  $1"; }
error()   { echo -e "${RED}${BOLD}error${RESET} $1"; exit 1; }
ask()     { echo -ne "${YELLOW}${BOLD}query${RESET} $1 [y/N] "; read -r REPLY < /dev/tty; }

# ─────────────────────────────────────────────
# OS DETECTION
# ─────────────────────────────────────────────

OS="$(uname -s)"
DISTRO="unknown"

if [[ "$OS" == "Linux" ]]; then
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        DISTRO=$ID
    fi
elif [[ "$OS" == "Darwin" ]]; then
    DISTRO="macos"
fi

# ─────────────────────────────────────────────
# DEPENDENCY MANAGEMENT
# ─────────────────────────────────────────────

check_dep() {
    command -v "$1" >/dev/null 2>&1
}

check_bash() {
    if ! check_dep bash; then
        error "Bash is not installed! gitman requires Bash 4.0+ to function."
    fi
}

install_deps() {
    check_bash
    info "Checking for dependencies..."
    
    DEPS_TO_INSTALL=()
    
    if ! check_dep git; then DEPS_TO_INSTALL+=("git"); fi
    if ! check_dep whiptail; then 
        if [[ "$DISTRO" == "debian" || "$DISTRO" == "ubuntu" ]]; then
            DEPS_TO_INSTALL+=("whiptail")
        elif [[ "$DISTRO" == "macos" ]]; then
            DEPS_TO_INSTALL+=("newt")
        else
            DEPS_TO_INSTALL+=("whiptail/newt")
        fi
    fi

    if [[ ${#DEPS_TO_INSTALL[@]} -gt 0 ]]; then
        warn "The following dependencies are missing: ${DEPS_TO_INSTALL[*]}"
        ask "Would you like to try installing them automatically?"
        if [[ "$REPLY" =~ ^[Yy]$ ]]; then
            case "$DISTRO" in
                ubuntu|debian)
                    sudo apt update && sudo apt install -y git whiptail
                    ;;
                fedora)
                    sudo dnf install -y git newt
                    ;;
                arch|manjaro)
                    sudo pacman -S --noconfirm git libnewt
                    ;;
                macos)
                    if ! check_dep brew; then
                        error "Homebrew is not installed. Please install it first: https://brew.sh/"
                    fi
                    brew install git newt
                    ;;
                *)
                    error "Unsupported distribution: $DISTRO. Please install ${DEPS_TO_INSTALL[*]} manually."
                    ;;
            esac
        else
            warn "Skipping dependency installation. gitman might not work correctly."
        fi
    else
        success "All core dependencies found."
    fi

    # Optional dependencies (gh)
    if ! check_dep gh; then
        info "GitHub CLI (gh) not found. This is optional but recommended for PR management."
        ask "Would you like to install gh?"
        if [[ "$REPLY" =~ ^[Yy]$ ]]; then
            case "$DISTRO" in
                ubuntu|debian)
                    sudo mkdir -p -m 755 /etc/apt/keyrings
                    if check_dep wget; then
                        wget -qO- https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
                    elif check_dep curl; then
                        curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
                    else
                        error "Neither wget nor curl found. Please install one of them first."
                    fi
                    sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
                    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
                    sudo apt update && sudo apt install gh -y
                    ;;
                fedora)
                    sudo dnf config-manager --add-repo https://cli.github.com/packages/rpm/gh-cli.repo
                    sudo dnf install gh -y
                    ;;
                arch|manjaro)
                    sudo pacman -S --noconfirm github-cli
                    ;;
                macos)
                    brew install gh
                    ;;
                *)
                    warn "Please install gh manually: https://cli.github.com/"
                    ;;
            esac
        fi
    fi

    # Optional dependencies (tea)
    if ! check_dep tea; then
        info "Gitea CLI (tea) not found. This is optional."
        ask "Would you like to install tea?"
        if [[ "$REPLY" =~ ^[Yy]$ ]]; then
            case "$DISTRO" in
                arch|manjaro)
                    sudo pacman -S --noconfirm tea
                    ;;
                macos)
                    brew install tea
                    ;;
                *)
                    warn "Automatic installation for 'tea' is not yet supported for $DISTRO."
                    warn "Please install it manually: https://gitea.com/gitea/tea"
                    ;;
            esac
        fi
    fi
}

# ─────────────────────────────────────────────
# INSTALLATION
# ─────────────────────────────────────────────

do_install() {
    echo ""
    info "Installing gitman..."

    INSTALL_DIR="$HOME/.local/bin"
    BINARY_NAME="gitman"
    
    echo -e "Where would you like to install gitman?"
    echo -e "  1) User-local ($HOME/.local/bin) - Recommended"
    echo -e "  2) System-wide (/usr/local/bin) - Requires sudo"
    echo -ne "${YELLOW}${BOLD}choice${RESET} [1/2]: "
    read -r CHOICE < /dev/tty

    if [[ "$CHOICE" == "2" ]]; then
        INSTALL_DIR="/usr/local/bin"
        SUDO="sudo"
    else
        INSTALL_DIR="$HOME/.local/bin"
        SUDO=""
        mkdir -p "$INSTALL_DIR"
    fi

    # Check if gitman.sh exists locally, if not, download it
    if [[ ! -f "gitman.sh" ]]; then
        info "gitman.sh not found locally. Downloading from GitHub..."
        if command -v curl >/dev/null 2>&1; then
            curl -fsSL https://raw.githubusercontent.com/Rays-Tech-Services/gitman/main/gitman.sh -o gitman.sh
        elif command -v wget >/dev/null 2>&1; then
            wget -q https://raw.githubusercontent.com/Rays-Tech-Services/gitman/main/gitman.sh -O gitman.sh
        else
            error "Neither curl nor wget found. Cannot download gitman.sh."
        fi
        CLEANUP_GITMAN=true
    fi

    info "Copying gitman.sh to $INSTALL_DIR/$BINARY_NAME..."
    $SUDO cp gitman.sh "$INSTALL_DIR/$BINARY_NAME"
    $SUDO chmod +x "$INSTALL_DIR/$BINARY_NAME"

    if [[ "$CLEANUP_GITMAN" == true ]]; then
        rm gitman.sh
    fi

    success "gitman has been installed to $INSTALL_DIR/$BINARY_NAME"

    # Check if INSTALL_DIR is in PATH
    if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
        warn "$INSTALL_DIR is not in your PATH."
        
        # Detect Shell
        USER_SHELL=$(basename "$SHELL")
        info "Detected shell: $USER_SHELL"

        echo "To run gitman from anywhere, add it to your PATH:"
        case "$USER_SHELL" in
            fish)
                echo -e "  ${BOLD}fish_add_path $INSTALL_DIR${RESET}"
                echo "  (Run this command once in your terminal)"
                ;;
            zsh)
                echo -e "  ${BOLD}echo 'export PATH=\"\$PATH:$INSTALL_DIR\"' >> ~/.zshrc${RESET}"
                echo "  (Then restart your terminal or run 'source ~/.zshrc')"
                ;;
            *)
                echo -e "  ${BOLD}echo 'export PATH=\"\$PATH:$INSTALL_DIR\"' >> ~/.bashrc${RESET}"
                echo "  (Then restart your terminal or run 'source ~/.bashrc')"
                ;;
        esac
    fi

    echo ""
    info "Note: gitman is a Bash script and requires 'bash' to be installed."
    info "You can still use it while using $USER_SHELL as your primary shell."
}

# ─────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────

cat << "EOF"
          _ _                            
   __ _(_) |_ _ __ ___   __ _ _ __  
  / _` | | __| '_ ` _ \ / _` | '_ \ 
 | (_| | | |_| | | | | | (_| | | | |
  \__, |_|\__|_| |_| |_|\__,_|_| |_|
  |___/                             
EOF
echo "      Interactive Installer"
echo "─────────────────────────────────────────────"

install_deps
do_install

success "Installation complete! Run 'gitman' to get started."
