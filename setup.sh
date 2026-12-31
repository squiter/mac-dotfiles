#!/usr/bin/env bash

set -eou pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
code_dir="${HOME}/dev/code"
bin_dir="${HOME}/bin"

profile_helper="${script_dir}/home/bin/dotfiles-profile"
machine_profile="$(bash "${profile_helper}" get 2>/dev/null || true)"

if [[ -z "${machine_profile}" ]]; then
    if [[ ! -t 0 ]]; then
        echo "Machine profile is not set. Refusing to guess a personal profile non-interactively." >&2
        echo "Run 'update-dotfiles profile personal' or 'update-dotfiles profile decade' first." >&2
        exit 1
    fi

    echo "Which machine are you configuring?"
    echo "  1. Personal"
    echo "  2. Decade"
    choice=""
    while true; do
        printf 'Select [1/2]: '
        if ! IFS= read -r choice; then
            echo "No selection received; profile not set." >&2
            exit 1
        fi
        case "${choice}" in
            1|personal) machine_profile="personal"; break ;;
            2|decade) machine_profile="decade"; break ;;
            *) echo "Please enter 1 (Personal) or 2 (Decade)." ;;
        esac
    done

    bash "${profile_helper}" set "${machine_profile}"
fi

bash "${profile_helper}" apply
machine_profile="$(bash "${profile_helper}" get)"

if [[ -d $code_dir ]]; then
    echo "Project directories already created"
else
    mkdir -p $code_dir
fi

# To avoid having a ~/bin as an alias
if [[ -d $bin_dir ]]; then
    echo "~/bin directory already created"
else
    mkdir $bin_dir
fi

if [[ $(command -v brew) == "" ]]; then
    echo "Installing Hombrew"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
else
    brew update
fi

# Installing all dependencies from Brewfile
brew bundle --file="${script_dir}/Brewfile"
bash "${script_dir}/home/bin/install-android-sdk"
bash "${script_dir}/home/bin/install-tern"
bash "${script_dir}/home/bin/install-amphetamine-power-protect"

if [[ "${machine_profile}" == "decade" ]]; then
    echo "==> Decade profile selected, installing Decade dependencies..."
    brew bundle --file="${script_dir}/custom/decade/Brewfile"
else
    echo "==> Personal profile selected, installing personal dependencies..."
    brew bundle --file="${script_dir}/custom/personal/Brewfile"
fi

# Adding borders to windows
brew services start borders

# Git-lfs installation
git lfs install

# Configuring Mise
if [[ "$(command -v node)" != *"mise"* ]]; then
    echo "Installing nodejs..."
    mise install nodejs@22.2.0
    mise use --global nodejs@22.2.0
fi

if [[ "$(command -v yarn)" != *"mise"* ]]; then
    echo "Installing yarn..."
    mise install yarn@1.22.19
    mise use --global yarn@1.22.19
fi

if [[ "$(command -v erl)" != *"mise"* ]]; then
    echo "Installing erlang..."
    mise install erlang@27.2
    mise use --global erlang@27.2
fi

if [[ "$(command -v elixir)" != *"mise"* ]]; then
    echo "Installing elixir..."
    mise install elixir@1.18.1
    mise use --global elixir@1.18.1
fi

## Emacs Congig
emacs_version="emacs-plus@30"
ln -fs /opt/homebrew/opt/$emacs_version/Emacs.app /Applications

if [[ -e /Applications/Emacs.app ]]; then
    echo "Emacs.app already at /Applications"
else
    ln -fs /opt/homebrew/opt/$emacs_version/Emacs.app /Applications
fi

if [ ! -d "${code_dir}/emacs-dotfiles" ]; then
    git clone git@github.com:squiter/emacs-dotfiles.git $code_dir/emacs-dotfiles
else
    echo "Emacs already configured..."
fi

cd $code_dir/emacs-dotfiles
stow --verbose --target=$HOME dotfiles
cd -

## Navi cheatsheet repositories
for cheat_repo in cheats private-cheats; do
    if [ ! -d "${code_dir}/${cheat_repo}" ]; then
        git clone "git@github.com:squiter/${cheat_repo}.git" "${code_dir}/${cheat_repo}"
    else
        echo "Navi ${cheat_repo} already cloned..."
    fi
done

echo "Checking 1Password CLI access"
if ! op vault list >/dev/null 2>&1; then
    echo "Unable to access 1Password. Sign in to the 1Password app and enable its CLI integration."
    exit 1
fi

# Copy a 1Password field to a local file without exposing it in the shell.
copy_op_field_to () {
    local reference=$1
    local target=$2
    local temp_file

    temp_file=$(mktemp)

    echo "==> Getting ${reference} from 1Password and saving it at ${target}..."
    if ! op read "${reference}" > "${temp_file}"; then
        rm -f "${temp_file}"
        return 1
    fi

    if [ -s "${temp_file}" ]; then
        echo "Copying content to ${target}..."
        install -m 600 "${temp_file}" "${target}"
        rm -f "${temp_file}"
    else
        echo "The 1Password field ${reference} is empty!"
        rm -f "${temp_file}"
        return 1
    fi
}

## Setup Fish
if [ "${SHELL}" == "/opt/homebrew/bin/fish" ]; then
    echo "Homebrew fish 🐠 is your default shell!"
else
    echo "Setting your default shell to (homebrew) fish..."
    if ! grep -qx "/opt/homebrew/bin/fish" /etc/shells; then
        echo "/opt/homebrew/bin/fish" | sudo tee -a /etc/shells
    fi
    sudo chsh -s /opt/homebrew/bin/fish "$USER" || true
    echo "Shell setted to (homebrew) fish successefully!"
fi

colima_fish_completion_dir="${HOME}/.config/fish/completions"
colima_fish_completion="${colima_fish_completion_dir}/colima.fish"
if [ ! -f "${colima_fish_completion}" ]; then
    echo "Setting up 🐠 completion for Colima..."
    mkdir -p "${colima_fish_completion_dir}"
    colima completion fish > "${colima_fish_completion}"
fi

## Setup pre-commit hook to save Cursor extensions
if [ ! -f "${code_dir}/mac-dotfiles/.git/hooks/pre-commit" ]; then
    ln -sf $code_dir/mac-dotfiles/pre-commit-base ${code_dir}/mac-dotfiles/.git/hooks/pre-commit
fi

. $code_dir/mac-dotfiles/home/bin/sync_cursor_extensions

## Create the symlinks of my dotfiles (without linking directories)
## Existing real files (e.g. the default config.fish created on fish's first run)
## would make stow fail, and `--adopt` would overwrite the repo version with them.
## So back them up first and let the repo version win.
cd $code_dir/mac-dotfiles
while IFS= read -r -d '' file; do
    target="${HOME}/${file#home/}"
    # A symlinked parent directory can make the target the repo file itself.
    if [[ -e "$target" && ! -L "$target" && ! "$file" -ef "$target" ]]; then
        echo "Backing up existing ${target} to ${target}.bak"
        mv "$target" "${target}.bak"
    fi
done < <(find home -type f -print0)
stow --verbose --no-folding --target=$HOME home

## Install Neovim Tree-sitter parsers declared in home/.config/nvim/init.lua
nvim --headless '+lua require("nvim-treesitter").install(vim.g.emacs_parity_ts_parsers):wait(300000)' +qa

## OMP is installed by the Brewfile; sync portable settings and preserve machine-local ones
omp --version
bash "${script_dir}/home/bin/sync_omp_config"

## Restore the shared plugin revisions without copying private plugin settings
bash "${script_dir}/home/bin/sync_omp_plugins"

## Install/sync shared OMP skills into ~/.agents/skills
bash "${script_dir}/home/bin/sync_omp_skills"

## Ensure omp-memory nightly dream LaunchAgents and local store are configured
bash "${script_dir}/home/bin/setup-omp-memory-dream"

authinfo_file="${HOME}/.authinfo"
if [ ! -f "${authinfo_file}" ]; then
    echo "Fetching authinfo from 1Password..."
    copy_op_field_to "op://Personal/authinfo/notesPlain" "${authinfo_file}"
else
    echo "authinfo already configured..."
fi

## Ensure this personal Mac has its own token for op-agentes (asks for approval only when missing)
{ bash "${script_dir}/home/bin/setup-op-agentes" && bash "${script_dir}/home/bin/check-op-agentes"; } \
    || echo "Warning: op-agentes needs attention." >&2

echo "You could need some apps from https://sindresorhus.com/apps that was not available at Homebrew"
echo "Setup completed!"
