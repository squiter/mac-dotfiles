#!/usr/bin/env bash

set -eou pipefail

code_dir="${HOME}/dev/code"
bin_dir="${HOME}/bin"

# The Decade laptop is identified by its home directory
# (same rule used by the includeIf in home/.gitconfig)
is_decade_machine () {
    [[ "${HOME}" == "/Users/brunno.santos" ]]
}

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
    echo "Updating Homebrew"
    brew update
fi

# Installing all dependencies from Brewfile
brew bundle

if is_decade_machine; then
    echo "==> Decade machine detected, installing Decade dependencies..."
    brew bundle --file=custom/decade/Brewfile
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

echo "Synchronizing Bitwarden Vault"
if [[ ! $(bw login --check) ]]; then
    bw login
fi
bw sync

# Defining a function to get BW notes in a safe way
copy_bw_notes_to () {
    local secret=$1
    local target=$2

    echo "==> Getting ${secret} from Bitwarden and saving at ${target}..."
    bw get notes $secret > /tmp/$secret

    if [ -s /tmp/$secret ]; then
        echo "Coping content to ${target}..."
        cat /tmp/$secret > $target
        rm /tmp/$secret
    else
        echo "/tmp/${secret} is empty!"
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
    if [[ -e "$target" && ! -L "$target" ]]; then
        echo "Backing up existing ${target} to ${target}.bak"
        mv "$target" "${target}.bak"
    fi
done < <(find home -type f -print0)
stow --verbose --no-folding --target=$HOME home

authinfo_file="${HOME}/.authinfo"
if [ ! -f "${authinfo_file}" ]; then
    echo "Fetching authfinfo from Bitwarden..."
    copy_bw_notes_to authinfo $authinfo_file
else
    echo "authfinfo already configured..."
fi

iterm_colors_dir="${HOME}/.config/iterm2"
iterm_colors_file="${iterm_colors_dir}/shades-of-purple.itermcolors"
if [ ! -f "${iterm_colors_file}" ]; then
    echo "Fetching shades-of-purple.itermcolors from Github..."
    mkdir -p "${iterm_colors_dir}"
    curl -fsSL https://raw.githubusercontent.com/ahmadawais/shades-of-purple-iterm2/master/shades-of-purple.itermcolors -o "${iterm_colors_file}"
else
    echo "shades-of-purple.itermcolors already configured..."
fi

echo "You could need some apps from https://sindresorhus.com/apps that was not available at Homebrew"
echo "Setup completed!"
