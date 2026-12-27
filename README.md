# Three Windows Server 2022 Core Containers (Docker Compose)

Runs three standalone **Windows Server 2022 Core (CLI-only)** VMs inside Docker using [`dockurr/windows`](https://github.com/dockur/windows) with KVM hardware acceleration, connected on a shared bridge network (`windows-net`, `172.28.0.0/24`).

## Layout & Ports

| Service | Hostname (`HOST`) | Static IP | Web Viewer (default) | RDP (optional, commented out) | Storage |
| --- | --- | --- | --- | --- | --- |
| `win-srv-01` | `win-srv-01` | `172.28.0.11` | `http://127.0.0.1:8006` | `127.0.0.1:3389` | `./storage/win-srv-01` |
| `win-srv-02` | `win-srv-02` | `172.28.0.12` | `http://127.0.0.1:8007` | `127.0.0.1:3390` | `./storage/win-srv-02` |
| `win-srv-03` | `win-srv-03` | `172.28.0.13` | `http://127.0.0.1:8008` | `127.0.0.1:3391` | `./storage/win-srv-03` |

Only the Web Viewer ports (`8006`–`8008`) are published by default, bound to `127.0.0.1` via `BIND_ADDR`. Uncomment the RDP lines in `compose.yaml` if you want Remmina/RDP access later, and set `BIND_ADDR=0.0.0.0` in `.env` only if you intentionally want LAN access.

## Resource Allocation

This host currently has ~31 GiB RAM (~22 GiB available), 8 CPUs, and 641 GiB free disk, with `/dev/kvm` and `/dev/net/tun` present. Defaults in `.env.example`:

- `RAM_SIZE=4G` per container (12 GiB total; `2G` is also viable for lightweight Server Core labs)
- `CPU_CORES=2` per container (6 vCPUs total)
- `DISK_SIZE=64G` per container (sparse disk; up to 192 GiB max)

## Prerequisites

1. **Docker Engine running:** Make sure the Docker daemon socket is active (`docker info`). If it is stopped, start it with:
   ```bash
   sudo systemctl enable --now docker
   ```
2. **Port availability:** Check that ports `8006–8008` are free (`ss -tulpn`).
3. **Subnet conflict check:** Ensure `172.28.0.0/24` does not overlap with an existing network or VPN route (`ip route`).

## Quick Start

1. Create your `.env` file and set a strong password (Windows Server 2022 enforces password complexity):
   ```bash
   cp .env.example .env
   ```
   Edit `.env` and replace `WINDOWS_PASSWORD` (avoid using `Administrator` as `WINDOWS_USERNAME`).

2. Validate the resolved Compose file:
   ```bash
   docker compose config
   ```

3. Start the containers:
   ```bash
   docker compose up -d
   ```

4. Monitor installation progress in your browser or logs:
   - `http://127.0.0.1:8006` (`win-srv-01`)
   - `http://127.0.0.1:8007` (`win-srv-02`)
   - `http://127.0.0.1:8008` (`win-srv-03`)
   ```bash
   docker compose logs -f
   ```

## Avoid Downloading the ~6 GB ISO Three Times

By default, each service downloads Windows Server 2022 (~6 GB) into its own `./storage/<name>` directory. To download it once and reuse it:

1. Start only `win-srv-01` first (`docker compose up -d win-srv-01`) or download your own Windows Server 2022 ISO.
2. Save the ISO file at `./iso/win2022.iso` (for example, by copying the downloaded ISO from `./storage/win-srv-01/` once finished).
3. Uncomment `- ./iso/win2022.iso:/custom.iso` under all three services in `compose.yaml` (note: do **not** uncomment it before `./iso/win2022.iso` exists, or Docker will create an empty directory).
4. Start the remaining servers (`docker compose up -d`).

## Networking Notes

- Containers can reach each other by container name (`win-srv-01`, `win-srv-02`, `win-srv-03`) or static IP (`172.28.0.11`–`172.28.0.13`) over `windows-net`.
- `dockurr/windows` runs QEMU behind a container-internal NAT and forwards incoming traffic to the Windows guest (excluding management ports such as `8006`). For strict container-to-container or Windows Firewall tests, verify inbound rules inside each Windows guest (e.g., ICMP/RDP/WinRM).
- Avoid `stop_grace_period` below `2m` so Windows has time to shut down cleanly.

## Working in Server Core (CLI)

- **Edition:** `WINDOWS_EDITION=core` installs Windows Server 2022 Core (no Desktop shell). This applies at initial install time; changing `EDITION` later does not convert an existing VM disk under `./storage/`.
- **Console access:** The Web Viewer (`http://127.0.0.1:8006`–`8008`) is the default access port and opens directly into **SConfig** / command-line windows rather than a full desktop. (RDP ports `3389`–`3391` remain commented out in `compose.yaml` if you ever want them back.)
- **Direct SSH from Linux (optional):** Once booted, you can enable Windows' built-in OpenSSH Server via PowerShell inside each VM and publish port `22` (for example `127.0.0.1:2221:22`, `2222:22`, `2223:22` in `compose.yaml`) to connect with `ssh srvadmin@127.0.0.1 -p 2221`:
  ```powershell
  Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
  Start-Service sshd
  Set-Service -Name sshd -StartupType Automatic
  ```

## Management Commands

```bash
docker compose ps                  # Check container status
docker compose stop                # Graceful shutdown (up to 2m per VM)
docker compose up -d               # Start again
docker compose down                # Stop and remove containers/network (keeps ./storage)
```
