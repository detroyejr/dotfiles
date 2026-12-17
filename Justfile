default:
  just --list

setup: 
  ssh-add /home/detroyejr/.ssh/github_rsa && ssh-add /home/detroyejr/.ssh/mini_rsa

build-keep-going system:
  nixos-rebuild build --keep-going --flake /home/detroyejr/.config/dotfiles#{{system}}

build-local system:
  nixos-rebuild build --option builders "" --flake /home/detroyejr/.config/dotfiles#{{system}} 

build system:
  nixos-rebuild build --flake /home/detroyejr/.config/dotfiles#{{system}}

switch:
  nixos-rebuild switch --elevate sudo --ask-elevate-password --flake /home/detroyejr/.config/dotfiles#$(hostnamectl hostname)

boot:
  nixos-rebuild boot --elevate sudo --ask-elevate-password --flake /home/detroyejr/.config/dotfiles#$(hostnamectl hostname)

test:
  nixos-rebuild test --elevate sudo --ask-elevate-password --flake /home/detroyejr/.config/dotfiles#$(hostnamectl hostname)

remote-odp-2:
  nixos-rebuild switch --builders "root@odp-3 x86_64-linux; root@odp-4 x86_64-linux; root@odp-5 x86_64-linux" --flake /home/detroyejr/.config/dotfiles#odp-2 --build-host root@odp-2 --target-host root@odp-2

remote-odp-3:
  nixos-rebuild switch --builders "root@odp-2 x86_64-linux; root@odp-4 x86_64-linux; root@odp-5 x86_64-linux" --flake /home/detroyejr/.config/dotfiles#odp-3 --build-host root@odp-3 --target-host root@odp-3

remote-odp-4:
  nixos-rebuild switch --builders "root@odp-2 x86_64-linux; root@odp-3 x86_64-linux; root@odp-5 x86_64-linux" --flake /home/detroyejr/.config/dotfiles#odp-4 --build-host root@odp-4 --target-host root@odp-4

remote-odp-5:
  nixos-rebuild switch --builders "root@odp-2 x86_64-linux; root@odp-3 x86_64-linux; root@odp-4 x86_64-linux" --flake /home/detroyejr/.config/dotfiles#odp-5 --build-host root@odp-5 --target-host root@odp-5

[parallel]
remote-all: remote-odp-2 remote-odp-3 remote-odp-4 remote-odp-5

core:
  just \
    build-keep-going odp-1 \
    build-keep-going longsword \
    build-keep-going mongoose \
    build-keep-going pelican \
    build-keep-going razorback \
    build-local odp-1 \
    build-local mongoose \
    build-local pelican \
    build-local razorback


checkout-initial:
  git checkout main

pull:
  git pull --rebase

checkout-lockfile:
  git checkout origin/update_flake_lock_action --detach
  git rebase origin/main

rebase-lockfile:
	git checkout main && \
		git pull --rebase && \
		git rebase origin/update_flake_lock_action && \
		git push -u origin main

stash:
  git stash

stash-apply:
  git stash apply

cleanup:
  rm result

copy-cache system:
  nix copy --to ssh://detroyejr@odp-3 .#nixosConfigurations.{{system}}.config.system.build.toplevel
  nix copy --to ssh://detroyejr@odp-4 .#nixosConfigurations.{{system}}.config.system.build.toplevel

ci:
  if [ -z "$SSH_AUTH_SOCK" ]; then eval "$(ssh-agent -s)"; fi && just setup && just stash checkout-initial pull checkout-lockfile core cleanup rebase-lockfile stash-apply

# Upgrade after nix profile add --impure.
profile:
  nix profile upgrade dotfiles

link-omarchy:
  ln -sfn $HOME/.config/dotfiles/dotfiles/omarchy/hypr $HOME/.config/hypr
