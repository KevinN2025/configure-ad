# Active Directory Lab: Windows Server 2022 Core in Docker on Fedora Workstation

A single Windows Server 2022 Core VM (`win-srv-01`) run with Docker Compose and [`dockurr/windows`](https://github.com/dockur/windows) (QEMU/KVM inside a container), then configured as a domain controller for `corp.lab`.

| Item | Value |
| --- | --- |
| Service / computer name | `win-srv-01` / `WIN-SRV-01` |
| Container IP | `172.28.0.11` on `windows-net` (`172.28.0.0/24`) |
| Web console (noVNC) | `http://127.0.0.1:8006` |
| RDP | `127.0.0.1:3389` (TCP/UDP) |
| VM disk | `./storage/win-srv-01` |
| Domain / NetBIOS | `corp.lab` / `CORP` |

> **About the screenshots:** they come from two installs. The Active Directory screenshots (Part 3) were taken on an earlier install of the VM. The Windows setup screenshots (Part 1) are from a later clean reinstall, which starts in `WORKGROUP` until Part 3 is repeated on it.

## Contents

1. [Install the VM](#part-1-install-the-vm)
2. [Manage the container](#part-2-manage-the-container)
3. [Configure Windows Server and Active Directory](#part-3-configure-windows-server-and-active-directory)
4. [Troubleshooting and notes](#troubleshooting-and-notes)

## Install Docker

If you don't have Docker installed, install it with your package manager:

```bash
# Fedora
sudo dnf install moby-engine docker-compose

# Ubuntu
sudo apt update && sudo apt install docker.io docker-compose-v2

# Debian 13 or newer
sudo apt update && sudo apt install docker.io docker-compose

# Arch Linux
sudo pacman -Syu docker docker-compose

# openSUSE
sudo zypper install docker docker-compose
```

Then start Docker and check the installation:

```bash
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"   # run docker without sudo; log out and back in
docker --version && docker compose version
```

Membership in the `docker` group is equivalent to root access. These are the distribution packages; for Docker's own `docker-ce` packages, see the [official install guide](https://docs.docker.com/engine/install/).

### Windows

- [Install Docker Desktop on Windows](https://docs.docker.com/desktop/setup/install/windows-install/)
- [Set up the WSL 2 backend](https://docs.docker.com/desktop/features/wsl/)
- [Install WSL](https://learn.microsoft.com/en-us/windows/wsl/install)

This lab needs `/dev/kvm`, so on Windows it requires Windows 11 with nested virtualization. Windows 10 is not supported. See the [`dockurr/windows` FAQ](https://github.com/dockur/windows#faq-) for compatibility details.

## Prerequisites

- Linux host with Docker Engine and Compose
- `/dev/kvm` and `/dev/net/tun`
- Free ports `8006` and `3389` (`ss -tulpn`)
- No existing route or network overlapping `172.28.0.0/24` (`ip route`)
- Disk space for the ISO download (~6 GB) and the VM disk (up to 64 GB, sparse)

## The `storage/` directory is not in this repository

I couldn't commit `storage/`: the VM disks total about 13 GB (`data.img` alone is 5.7 GB, and 7.1 GB in the backup), far over GitHub's 100 MB per-file limit. The disks can also hold password hashes and other secrets.

![du output showing storage/ at 13G](docs/screenshots/20-storage-size.png)

You need to grab the Windows image for Docker yourself:

```bash
docker pull dockurr/windows:latest
```

That is only the container image. The Windows Server ISO (~6 GB) downloads automatically on the first `docker compose up -d`, and a fresh `storage/win-srv-01` is created. Your VM starts clean, so repeat [Part 3](#part-3-configure-windows-server-and-active-directory) to set up the domain.

## Part 1: Install the VM

### 1. Check that Docker is running

```bash
systemctl status docker
# If it is stopped:
sudo systemctl enable --now docker
```

![Docker service active and running](docs/screenshots/01-docker-service.png)

### 2. Create `.env`

```bash
cp .env.example .env
```

Replace `WINDOWS_PASSWORD` with a strong password. Never commit `.env`.

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINDOWS_VERSION` | `2022` | Resolves to the Server 2022 **Evaluation** ISO |
| `WINDOWS_EDITION` | `core` | Server Core (no desktop); applies at install time only |
| `RAM_SIZE` / `CPU_CORES` / `DISK_SIZE` | `4G` / `2` / `64G` | VM resources |
| `WINDOWS_USERNAME` / `WINDOWS_PASSWORD` | `srvadmin` / *(required)* | Local account created at install |
| `BIND_ADDR` | `127.0.0.1` | Host address for published ports; `0.0.0.0` exposes them to the LAN |

### 3. Validate and start

```bash
docker compose config --quiet      # prints nothing when valid (plain `config` prints the password)
docker compose up -d win-srv-01
docker compose logs -f win-srv-01  # download and install progress
```

![Network created and container started](docs/screenshots/02-compose-up.png)

### 4. Watch Windows install

Open `http://127.0.0.1:8006`. Installation is unattended.

![Windows Setup installing the server operating system](docs/screenshots/03-windows-setup.png)

![Windows for Docker boot screen](docs/screenshots/04-windows-boot.png)

When it finishes, Server Core opens **SConfig**.

![SConfig on a fresh install, in WORKGROUP](docs/screenshots/05-fresh-sconfig.png)

## Part 2: Manage the container

### Check status

```bash
docker ps
```

![docker ps showing win-srv-01 up with ports 8006 and 3389](docs/screenshots/06-docker-ps.png)

### Stop

```bash
docker compose stop win-srv-01     # graceful, allows up to 2 minutes
```

The screenshot uses `docker stop <container-id>` and shows `Ctrl+C` while waiting. The following `docker ps` shows the container is no longer running. Windows takes a while to shut down, so let the command finish.

![Stopping the container](docs/screenshots/07-docker-stop.png)

![Web console reporting that the container has stopped](docs/screenshots/08-web-stopped.png)

### Start again

```bash
docker compose start win-srv-01    # or: docker start win-srv-01
```

![Container started again](docs/screenshots/09-docker-start.png)

The helper script `./start-win-srv-01.sh` starts the service, opens the web console and drops into a shell in the Linux wrapper container (not Windows).

### Remove or reinstall

```bash
docker compose down                # removes container and network, keeps ./storage
```

For a clean reinstall that keeps a backup of the current VM:

```bash
docker compose down
mv storage/win-srv-01 storage/win-srv-01.bak   # pick an unused backup name
docker compose up -d win-srv-01
```

To restore: run `docker compose down`, move the new `storage/win-srv-01` aside, rename the backup to `storage/win-srv-01`, then `docker compose up -d`.

## Part 3: Configure Windows Server and Active Directory

Run these inside Windows through the web console.

### 1. Check for updates

In SConfig choose `6` (Install updates), then `1` (All quality updates).

![No applicable updates](docs/screenshots/10-updates.png)

### 2. Open PowerShell

Choose `15` in SConfig. This screenshot was taken after promotion, so it already shows `Domain: corp.lab`.

![SConfig option 15](docs/screenshots/11-sconfig-domain.png)

`Set-SConfig -AutoLaunch $false` stops SConfig from opening at sign-in.

### 3. Inspect the system

```powershell
Get-ComputerInfo
whoami
ls
```

![Get-ComputerInfo output](docs/screenshots/12-computerinfo.png)

![whoami and directory listing](docs/screenshots/13-whoami.png)

### 4. Install the AD DS role

```powershell
Get-DnsClientCache
Get-PSDrive -PSProvider FileSystem
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
```

The first attempt in the screenshot failed with `A positional parameter cannot be found that accepts argument '-'` because of a stray space (`- IncludeManagementTools`). Removing it succeeded.

![AD DS role installation](docs/screenshots/14-install-adds.png)

```powershell
Get-WindowsFeature AD-Domain-Services, RSAT-AD-PowerShell
```

![Both features installed](docs/screenshots/15-verify-features.png)

### 5. Promote to domain controller

*No screenshot of this step.* This creates a new forest with AD-integrated DNS and reboots. It prompts for a DSRM recovery password.

```powershell
Import-Module ADDSDeployment
$DsrmPass = Read-Host -AsSecureString "Enter DSRM Recovery Password"

Install-ADDSForest `
  -DomainName "corp.lab" `
  -DomainNetbiosName "CORP" `
  -ForestMode "WinThreshold" `
  -DomainMode "WinThreshold" `
  -InstallDns:$true `
  -SafeModeAdministratorPassword $DsrmPass `
  -Force
```

`WinThreshold` is the Windows Server 2016 functional level. After the reboot (a few minutes), sign in with the domain account.

### 6. Verify the domain and forest

```powershell
Get-ADDomain | Select DNSRoot, NetBIOSName, DomainMode, PDCEmulator
Get-Service NTDS, DNS, NetLogon, KDC, DFSR, W32Time | Select Name, Status, StartType
```

![Domain information and running AD services](docs/screenshots/16-domain-services.png)

```powershell
Get-ADForest | Select Name, ForestMode, RootDomain, Domains
```

![Forest information](docs/screenshots/17-forest.png)

### 7. Check DC health and shares

```powershell
dcdiag /q
Get-SmbShare | where Name -in "SYSVOL", "NETLOGON"
```

`SYSVOL` and `NETLOGON` are published. `dcdiag /q` reported a failed **`DFSREvent`** test (warnings or errors in the last 24 hours after SYSVOL was shared). This is often leftover from first boot after promotion, but it was not confirmed here. Re-run after 24 hours and check the DFS Replication event log if it persists.

![dcdiag result and SYSVOL/NETLOGON shares](docs/screenshots/18-dcdiag-shares.png)

### 8. Create an OU, user and group

*No screenshot of the creation commands.*

```powershell
New-ADOrganizationalUnit -Name "LabUsers" -Path "DC=corp,DC=lab"

$UserPass = Read-Host -AsSecureString "Enter password for jdoe"
New-ADUser -Name "Jane Doe" -GivenName "Jane" -Surname "Doe" `
  -SamAccountName "jdoe" -UserPrincipalName "jdoe@corp.lab" `
  -Path "OU=LabUsers,DC=corp,DC=lab" -AccountPassword $UserPass -Enabled $true

New-ADGroup -Name "IT-Support" -GroupScope Global -GroupCategory Security -Path "OU=LabUsers,DC=corp,DC=lab"
```

### 9. Add the user to the group and verify

```powershell
Get-ADUser -Filter * -SearchBase "OU=LabUsers,DC=corp,DC=lab" | Select Name, SamAccountName, Enabled
Get-ADGroupMember -Identity "IT-Support" | Select Name, SamAccountName   # empty before adding
Add-ADGroupMember -Identity "IT-Support" -Members "jdoe"
Get-ADGroupMember -Identity "IT-Support" | Select Name, SamAccountName   # now lists Jane Doe
```

![jdoe added to IT-Support](docs/screenshots/19-users-groups.png)

## Troubleshooting and notes

- **`Conflict. The container name "/win-srv-01" is already in use`:** a container with that name exists, possibly created from another project folder. Check where its data lives, then remove the container (the bind-mounted disk is kept):
  ```bash
  docker inspect win-srv-01 --format '{{range .Mounts}}{{.Source}}{{end}}'
  docker rm -f win-srv-01
  ```
- **`network windows-net exists but was not created for project`:** remove the unused network with `docker network rm windows-net`, then run `docker compose up -d` again.
- **Guest networking:** leave the Windows NIC on DHCP. Do not assign `172.28.0.11` inside Windows, as that breaks the container NAT.
- **Evaluation license:** Server 2022 Evaluation is time-limited (180 days).
- **ISO reuse:** to avoid another download, save the ISO as `./iso/win2022.iso` and uncomment the `/custom.iso` volume line in `compose.yaml`. The file must exist first.
- **Never commit** `.env` or `storage/` (the VM disk holds the domain database and password hashes).
