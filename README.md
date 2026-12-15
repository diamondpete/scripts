## Scripts
| Path | Purpose |
| --- | --- |
| `Debian/nvidia-update` | Update, reinstall, or install a specific NVIDIA driver (signed DKMS module) |
| `Debian/beszel-hba-temps.sh` | Export CPU package, network chip, NVMe and LSI/Broadcom HBA (storcli) temperatures for the Beszel agent, with drives and HBAs named after the VM using them; install to `/usr/local/sbin` (Proxmox host) |
| `Emby/emby-update` | Install the latest (or a given) Emby Server release |
| `Emby/update-emby-owner` | Switch the Emby service to run as UID 1000; called by `emby-update` |
| `Plex/plex-update` | Install the latest public (or a given) Plex Media Server release |
| `Komga/komga-updater` | Back up, update, and clean up Komga in one go |
| `Komga/komga-*` | Individual Komga backup / update / cleanup steps |
| `Komga/komga.conf` | Shared Komga settings, installed as `/usr/local/etc/komga.conf` |
| `Services/*.service` | systemd units for Komga and Sonarr |
| `Services/beszel-hba-temps.*` | systemd service and timer that run `beszel-hba-temps.sh` every minute |
| `FreeBSD/rpoudriere` | Update poudriere ports trees, reapply patches, bulk build |
| `FreeBSD/port-test` | Build a port and its test dependencies in a poudriere jail |
| `FreeBSD/pkg-update-push` | Report pending package updates on the host and its running jails to an Uptime Kuma push monitor; install to `/usr/local/sbin` |
| `FreeBSD/pkg-update-push.conf` | Template for the monitor's host, port and token, installed as `/usr/local/etc/pkg-update-push.conf` (the real values are not kept in git) |
| `Windows/windows-update-push.ps1` | Report pending Windows Update and winget updates to an Uptime Kuma push monitor |
| `Windows/windows-update-push.conf` | Template for the monitor's host, port and token, installed as `C:\ProgramData\windows-update-push.conf` (the real values are not kept in git) |
| `ZSH/.zshrc` | zsh config for Linux and FreeBSD; copy to `~/.zshrc` |
| `ZSH/zshrc.local.example` | Template for `~/.zshrc.local`, the per-machine file for private aliases and setting overrides (not kept in git) |

## Dependencies
Komga: `sudo apt install openjdk-21-jre jq wget sqlite3`

Plex: `sudo apt install jq wget`

Emby / NVIDIA: `sudo apt install wget`

# Acknowledgements
Komga Scripts modifed for use on Debian sourced from [Fuji44 Komga TrueNAS Plugin](https://github.com/fuji44/iocage-plugin-komga)

Update Emby Owner Script sourced from [Forum Topic 78581](https://emby.media/community/index.php?/topic/78581-how-to-change-the-user-emby-runs-as/).
