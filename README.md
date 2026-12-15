# dotfiles

## Introduction

Personal dotfiles, containing Git and minimal Neovim configurations for a
clean Linux installation or Linux-based dev container. `setup.sh` links
`config/git` and `config/nvim` to `$XDG_CONFIG_HOME/{git,nvim}` (default
`~/.config/{git,nvim}`) without network access, and never overwrites existing
files silently — anything in the way is backed up to
`~/.dotfiles-backup/<timestamp>/` first.

## Usage

```bash
./setup.sh init             # create symlinks
./setup.sh init --dry-run   # show what would be done
./setup.sh status           # show current link state
./setup.sh deinit           # remove symlinks created by this repo
./setup.sh deinit --restore # remove symlinks and restore the latest backup
```

`init` is idempotent. `deinit` only removes symlinks that point inside this
repo's `config/` directory.

`config/git/github` and `config/git/eom` are identity fragments with placeholder
emails; fill them in and enable the commented `[includeIf]` examples in
`config/git/config` to use them.
