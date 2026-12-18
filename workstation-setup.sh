#!/usr/bin/env bash
# ==============================================================================
# Rob Meijerink - Workstation Bootstrap Script
# ==============================================================================
set -e

REPO_URL="https://github.com/robmeijerink/workstation-setup.git"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/my-ansible-worksetup.XXXXXX")"

# --- 1. Bootstrap Ansible & Dependencies ---
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    # Fedora logic (O(1) execution check)
    if ! command -v ansible &> /dev/null; then
        echo "Installing Ansible via DNF..."
        sudo dnf install -y ansible git curl procps-ng file
    fi

elif [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS logic
    # Apple Silicon: refuse to run under Rosetta (e.g. an Intel Homebrew/terminal carried
    # over by Migration Assistant); everything must be native arm64 in /opt/homebrew.
    if [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null)" == "1" ]]; then
        echo "This shell runs under Rosetta (x86_64). Open a native arm64 terminal and run again." >&2
        exit 1
    fi
    if [[ "$(uname -m)" == "arm64" && -x /usr/local/bin/brew ]]; then
        echo "WARNING: an Intel Homebrew exists in /usr/local (Migration Assistant?)." >&2
        echo "         The native Homebrew in /opt/homebrew is used; consider removing the old one." >&2
    fi

    # Homebrew's installer needs sudo, but NONINTERACTIVE mode cannot ask for a
    # password: ask once here and keep the credentials fresh until this script exits.
    sudo -v
    while true; do sudo -n true; sleep 50; kill -0 "$$" || exit; done 2>/dev/null &

    # Prefer an existing native Homebrew that is not on PATH yet (fresh shell).
    if [[ -x /opt/homebrew/bin/brew ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
    fi

    if ! command -v brew &> /dev/null; then
        echo "Installing Homebrew..."
        # Note: Do not run xcode-select manually. The brew script handles it synchronously.
        NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv 2>/dev/null)"
    fi

    if ! command -v ansible &> /dev/null; then
        echo "Installing Ansible via Homebrew..."
        brew install git curl ansible
    fi
fi

# --- 2. Install Required Ansible Collections ---
echo "Ensuring required Ansible Galaxy collections are present..."
ansible-galaxy collection install community.general ansible.posix

# --- 3. Repository Preparation ---
echo "Cloning setup repository..."
git clone "$REPO_URL" "$TMP_DIR"

# --- 4. Execute Playbook ---
echo "Executing Ansible playbook..."
cd "$TMP_DIR"
ansible-playbook local.yml --ask-become-pass

# --- 5. Cleanup ---
echo "Cleaning up temporary files..."
cd ~
rm -rf "$TMP_DIR"

echo "Workstation setup has finished securely!"