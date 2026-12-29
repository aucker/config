# Ubuntu Server bootstrap on a ThinkBook

Use this checklist after installing Ubuntu Server. The reference machine is
`amadeus`, a Lenovo ThinkBook 14 G4+ ARA (21D0) running Ubuntu 26.04.1 LTS
on x86-64. Settings were checked on 2026-12-22. Run the commands in Bash as
your normal sudo-capable account. Keep local console access until you have
verified SSH after a reboot.

| Layer | What worked on amadeus |
| --- | --- |
| Hardware | Firmware charge conservation enabled, low-power platform profile, lid ignored |
| Network | Netplan with systemd-networkd, Wi-Fi, Ethernet, OpenSSH and Tailscale |
| System | apt for system services, drivers, Git, GNU Stow and bootstrap tools |
| CLI | Multi-user Nix, Flakes, standalone Home Manager and 14 packages |
| Dotfiles | Stow links Fish and Git. Bash remains the login shell |
| Git | Host-local identity, OpenPGP signing and a Gitleaks pre-commit hook |

## 1. Establish network access

During installation, create the admin account, enable OpenSSH and provision
your public key. Start with a working wired connection if available. Identify
the new machine's actual interfaces before editing anything.

```bash
hostnamectl
ip -br link
ip -br address
ip route
networkctl list
resolvectl status
sudo ls -l /etc/netplan
```

On amadeus the installer left `00-installer-config.yaml` and Wi-Fi uses
`99-wifi.yaml`. The interfaces were `enp2s0` and `wlo1`. Wi-Fi was up and
Ethernet was down at inspection. The original addressing, DNS and route
metrics were not verified. Preserve any working installer configuration.

For a new Wi-Fi connection, back up Netplan outside its configuration
directory. Use `sudoedit /etc/netplan/99-wifi.yaml` only after checking for
an existing definition of the same interface. This example uses DHCP.
Replace the interface, SSID and passphrase locally. Never commit the file.

```bash
sudo cp -a /etc/netplan "/root/netplan-before-$(date +%Y%m%d-%H%M%S)"
```

```yaml
network:
  version: 2
  renderer: networkd
  wifis:
    wlo1:
      dhcp4: true
      access-points:
        "YOUR_SSID":
          password: "YOUR_WIFI_PASSPHRASE"
```

```bash
sudo chmod 600 /etc/netplan/99-wifi.yaml
sudo netplan generate
sudo netplan try --timeout 120
```

While the trial is running, verify a second SSH login from another machine
and check `ip route` and `getent hosts archive.ubuntu.com`. Confirm only if
connectivity works. If the trial expires, verify both the live routes and
the files on disk before rebooting. Restore the backed-up YAML from the
console if needed. See [Netplan's rollback caveats](https://netplan.readthedocs.io/en/stable/netplan-try/).

## 2. Bootstrap apt and remote access

The reference host uses USTC for Ubuntu packages in
`/etc/apt/sources.list.d/ubuntu.sources`. Keep the default Ubuntu mirrors
if they work well. When switching mirrors, preserve the Ubuntu release,
components, security updates and signing key configuration.

```bash
sudo apt update
sudo apt install git stow curl ca-certificates xz-utils python3 gnupg nano openssh-server
sudo sshd -t
systemctl status ssh.socket ssh.service --no-pager
```

Ubuntu can start SSH through socket activation. If neither unit is active,
enable the socket with `sudo systemctl enable --now ssh.socket`. Test
`ssh USER@SERVER_ADDRESS` from another machine before closing the console.

For the private network, follow the [Tailscale Linux installation guide](https://tailscale.com/download/linux)
for this Ubuntu release. The reference host uses the Tailscale apt repository.
After installing the package, enroll this machine and test from another
authorized device. Keep ordinary OpenSSH available during enrollment.

```bash
sudo systemctl enable --now tailscaled
sudo tailscale up
tailscale status
tailscale ip -4
```

Test ordinary SSH to the Tailscale address. A `tailscale0` interface alone
does not verify remote access. Keep enrollment credentials off Git.

## 3. Configure laptop power

Skip these laptop-specific writes on unsupported hardware. Inspect the
available controls first. The Lenovo switch and the firmware power profile
are independent.

```bash
cat /sys/class/dmi/id/product_version
grep . /sys/class/power_supply/BAT0/{status,capacity,cycle_count,energy_full,energy_full_design}
cat /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode
cat /sys/firmware/acpi/platform_profile{,_choices}
cat /sys/devices/system/cpu/cpu0/cpufreq/{scaling_driver,scaling_governor,energy_performance_preference}
```

The original battery report showed 54.21 Wh full capacity versus 62 Wh
design capacity, about 87.4% health at 180 cycles. The percentage shown by
`capacity` is the current charge. It is separate from battery health.

On this ThinkBook the following settings reproduce the observed values.
Record the old values first. Adjust the device path if necessary.

```bash
mode=/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode
profile=/sys/firmware/acpi/platform_profile
if test -f "$mode"; then
    echo 1 | sudo tee "$mode"
    cat "$mode"
fi
if grep -qw low-power /sys/firmware/acpi/platform_profile_choices 2>/dev/null; then
    echo low-power | sudo tee "$profile"
    cat "$profile"
fi
```

- `1` enables Lenovo's firmware-defined charge limit. The precise limit was
  not measured. A high existing charge can take time to fall. Write `0` to
  restore normal full charging. See [Lenovo charge controls](https://linrunner.de/tlp/settings/bc-vendors.html).
- The observed driver was `amd-pstate-epp`, governor `powersave`, and energy
  preference `balance_performance`. Leave CPU tuning alone initially.
  Restore the previous platform profile if performance suffers.
- Verify both controls again after reboot and an AC disconnect/reconnect.
  Persistence has not been established for a fresh installation.

To keep the server reachable with the lid closed, create or merge the
following drop-in using `sudoedit`. Review existing settings first.

```bash
sudo install -d /etc/systemd/logind.conf.d
sudoedit /etc/systemd/logind.conf.d/10-server-lid.conf
```

```ini
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
```

Check `systemd-analyze cat-config systemd/logind.conf`. Apply at the next
planned reboot. Test SSH with the lid closed and ensure vents remain clear.
This also ignores the lid on battery power. Critical-battery shutdown,
automatic AC recovery and protection against other suspend triggers remain
separate checks. Do not assume they are configured.

## 4. Clone the repository and install Nix

Use an unused checkout path. For an existing checkout, inspect
`git status --short` first and skip cloning.

```bash
git clone https://github.com/aucker/config.git "$HOME/config"
cd "$HOME/config"
installer=$(mktemp)
curl --proto '=https' --tlsv1.2 -fsSL https://nixos.org/nix/install -o "$installer" && sh "$installer" --daemon
rm -f "$installer"
```

Use the [official multi-user installer](https://nixos.org/download/) as a
regular user. If you need a proxy, configure it locally before installation.
The installer on amadeus picked up the proxy environment. Check the daemon
drop-in under `/etc/systemd/system/nix-daemon.service.d/` locally. Avoid
publishing proxy endpoints or credentials. The interactive client and the
system daemon can have different network environments.

Start a fresh login or source the matching script in the current shell.

```bash
source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
nix --version
systemctl is-active nix-daemon.socket
nix store info
```

In Fish, use `source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish`.
The installer may already provide `/etc/fish/conf.d/nix.fish`.

### Enable Flakes and configure downloads

Merge the following settings into `/etc/nix/nix.conf` with `sudoedit`.
Keep the installer settings. Only the first line is required for the Flakes
workflow. The remaining settings reproduce the mirror and timeout choices
on amadeus. Keep signature verification enabled.

```ini
extra-experimental-features = nix-command flakes
substituters = https://mirrors.ustc.edu.cn/nix-channels/store?priority=10 https://cache.nixos.org
connect-timeout = 10
download-attempts = 3
```

```bash
sudo systemctl restart nix-daemon
nix config show experimental-features
nix config show substituters
nix registry add nixpkgs https://mirrors.ustc.edu.cn/nix-channels/nixpkgs-unstable/nixexprs.tar.xz
nix -vv run nixpkgs#hello
nix run nixpkgs#fastfetch
```

The optional registry override speeds up short references such as
`nixpkgs#hello` on this network. Remove it with `nix registry remove nixpkgs`
if the default works better. It does not change the explicit inputs in
`nix/flake.nix`. The [USTC binary cache](https://mirrors.ustc.edu.cn/help/nix-channels.html)
serves built packages. It does not redirect source archives or GitHub.

On the first installation the legacy root channel update stalled after
`nss-cacert`. The installer completed with a channel warning. A successful
`nix store info` and `nix run nixpkgs#hello` are more useful checks here
than retrying that channel. Use verbose output to identify the slow URL.
An HTTP 200 response alone does not demonstrate a complete download.

## 5. Activate the repository's Home Manager configuration

The committed target is `aucker@amadeus`. For a different account or machine,
add a host file based on `nix/hosts/amadeus.nix`, expose the corresponding
target in `nix/flake.nix`, and stage new Nix files. Match the account, home
directory and architecture. Substitute the new target below. Check the Git
diff before activating. Keep the existing state version for an existing home.

A fresh machine has no `home-manager` command yet. Build its activation
package directly. The lock file pins the tested inputs. Skip the original
one-time migration from individually installed Nix packages.

```bash
cd "$HOME/config"
target='aucker@amadeus'
build_dir=$(mktemp -d)
nix build --no-update-lock-file --out-link "$build_dir/generation" \
  "./nix#homeConfigurations.\"$target\".activationPackage"
```

After the build succeeds, check the target and activate as the same user.

```bash
"$build_dir/generation/activate"
home-manager generations
nix profile list
for tool in fish fzf fd bat rg zoxide eza starship btop fastfetch jq lazygit nvim tmux; do
    command -v "$tool" || echo "Missing: $tool"
done
```

After verifying activation, remove the temporary build link with
`unlink "$build_dir/generation" && rmdir "$build_dir"` in the same shell.

On amadeus, generation 2 supplied all 14 tools through `home-manager-path`.
A fresh installation may begin at generation 1. The expected tools are
declared in [packages.nix](../nix/packages.nix). Avoid installing duplicates
with `nix profile add`. The repository tracks GitHub’s `nixpkgs-unstable`
branch for explicit updates. Commit `nix/flake.lock` with `nix/flake.nix`
to reproduce the exact revision. A fresh bootstrap needs access to the
locked sources even when the USTC binary cache works. See the [Nix pilot roadmap](../ARCHITECTURE_ROADMAP.md#nix-pilot-on-ubuntu).

## 6. Deploy Fish and Git with Stow

Preview the two packages separately from the full Linux profile. Check for
existing Git hooks, Git identities and local Fish files before linking.

```bash
cd "$HOME/config"
./bin/dotfiles --dry-run install fish git
```

If Fish already has a regular `config.fish`, back it up outside the repository.
Move only host-specific functions such as `proxy_on` and `proxy_off` into
`~/.config/fish/local.fish` with mode 600. Review both versions and resolve
any remaining conflicts before proceeding. Avoid adopting local secrets
into the repository. See the [dotfiles bootstrap guide](bootstrap.md).

```bash
./bin/dotfiles install fish git
./bin/dotfiles status fish git
```

The reference host had 8 Fish links and 5 Git links. Keep Bash as the
login shell. If automatic interactive Fish is desired, add this once at
the end of `~/.bashrc`, after Nix initialization.

```bash
if [[ $- == *i* ]] && command -v fish >/dev/null 2>&1; then
    exec fish
fi
```

Keep the current terminal open. From a second SSH session verify
`type -a fish fzf fd`, Ctrl-R history selection, Git completions and the
local proxy functions. Also run `ssh USER@SERVER_ADDRESS 'echo ok'` from
the client to test non-interactive commands.

On `amadeus`, run `fish_greeting full` in Fish and compare the battery row
with `cat /sys/class/power_supply/BAT0/{capacity,status}`. The compact
greeting shows the charge percentage. The full view also shows the kernel's
charging state, which can be `Not charging` while conservation mode is
active. The greeting reads the battery without changing any power settings.

### Configure commits

Copy the host-local Git template only if absent. Enter the intended author
name and email. Enable signing only after provisioning the matching signing
key securely and checking `gpg --list-secret-keys`. The reference host uses
signed commits. Never put private key material or tokens in this checkout.

```bash
cd "$HOME/config"
cp -n ~/.config/git/config.local.example ~/.config/git/config.local
chmod 600 ~/.config/git/config.local
nano ~/.config/git/config.local
git var GIT_AUTHOR_IDENT
git var GIT_COMMITTER_IDENT
git config --show-origin --get core.hooksPath
git config --show-origin --get commit.gpgsign
```

The managed hook scans staged changes with Python and Gitleaks. Gitleaks
is separate from the 14 packages. Use a temporary Nix shell for a commit
if it is missing. Review the index before running the hook, which can also
format and restage C files.

```bash
git status --short
git diff --cached --check
nix shell nixpkgs#gitleaks -c git hook run pre-commit
```

Use `nix shell nixpkgs#gitleaks` for an interactive shell that includes the
scanner during the actual commit. Exclude generated `result` links.

## 7. Reboot, verify and maintain

After a planned reboot, check Wi-Fi and the default route, SSH over LAN
and Tailscale, charge conservation, platform profile, lid behavior, and
the Fish and Git checks above. Verify the daemon with `nix store info`.
Check `systemctl --failed` for unexpected failures.

For package changes, edit `nix/packages.nix` and run from the checkout.
Use the explicit flake even if an older copy exists in `~/.config/home-manager`.

```bash
cd "$HOME/config"
home-manager build --flake ./nix#aucker@amadeus
home-manager switch --flake ./nix#aucker@amadeus
home-manager generations
```

Keep a known-good generation and matching Git revision. To roll back,
run the previous generation's `activate` script from the store path shown
by `home-manager generations`, then restore the corresponding configuration
and lock file before switching again. See the [pilot handoff](nix-handoff.md).
