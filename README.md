# 🖥️ Infrastructure Status Monitor (`status.abhrankan.duckdns.org`)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Bash](https://img.shields.io/badge/Language-Bash%20%7C%20Python3-4EAA25?logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![Nginx](https://img.shields.io/badge/Web_Server-Nginx-009639?logo=nginx&logoColor=white)](https://nginx.org)
[![Systemd](https://img.shields.io/badge/Service-Systemd_Timer-CC2200?logo=linux&logoColor=white)](https://systemd.io/)

A lightweight, zero-dependency server telemetry collector, SSL certificate auditor, and HTML/JSON status dashboard generator. Built specifically for single-node and multi-domain infrastructure running on Linux (Amazon Linux 2023, Ubuntu, Debian, RHEL).

Live Service: **[status.abhrankan.duckdns.org](https://status.abhrankan.duckdns.org)** *(Password Protected)*

---

## ⚡ Overview

Most monitoring tools (Datadog, New Relic, Uptime Kuma) require continuous daemon processes, NodeJS runtimes, databases, or third-party cloud agents that consume significant RAM and CPU.

**This project takes a Unix-philosophy, zero-overhead approach:**
- **On-Demand Telemetry**: Runs as a lightweight **systemd timer** once every **5 minutes** (takes < 150ms).
- **Static Artifact Output**: Emits a standalone, beautiful HTML dashboard (`index.html`) and structured machine-readable JSON (`status.json`) directly to `/var/www/status/`.
- **Zero Heavy Runtimes**: Pure Bash + standard POSIX utilities + embedded Python 3 standard library (no `pip` dependencies).
- **Hardened Access**: Served statically through Nginx with HTTP Basic Auth, HSTS, and strict security headers.

---

## 🏗️ Architecture

```mermaid
flowchart TD
    A["systemd timer (every 5 min)"] --> B["/usr/local/bin/abhrankan-status"]
    B --> C1["System Metrics (df, free, uptime, loadavg)"]
    B --> C2["Process Health (Nginx & Cockpit status)"]
    B --> C3["Listening Sockets & Port Bindings (ss -tln)"]
    B --> C4["SSL Cert Expiry (/etc/letsencrypt/live/*)"]
    B --> C5["Public WAN IP Discovery (api.ipify.org)"]
    
    C1 & C2 & C3 & C4 & C5 --> D["Atomic JSON Generation (/var/www/status/status.json)"]
    C1 & C2 & C3 & C4 & C5 --> E["Standalone Dashboard Generation (/var/www/status/index.html)"]
    
    D & E --> F["Nginx Web Server (:443 SSL)"]
    F --> G["status.abhrankan.duckdns.org (HTTP Basic Auth)"]
```

---

## 🔍 Monitored Telemetry & Health Checks

| Check | Tool / Mechanism | Healthy State | Alert Threshold |
| :--- | :--- | :--- | :--- |
| **System Uptime & Load** | `/proc/loadavg`, `uptime -p` | Normal load levels | Unusually high spike |
| **Memory Utilization** | `free -h` | Available RAM within bounds | High memory pressure |
| **Root Disk Capacity** | `df -h /` | Sufficient root storage | Low disk space |
| **Nginx Web Server** | `systemctl is-active nginx` | `active` | Non-zero exit code |
| **HTTP/HTTPS Ports** | `ss -tln` checking `:80` & `:443` | Present | Missing listener |
| **Cockpit Socket** | `systemctl is-active cockpit.socket` | `active` | Inactive / failed |
| **Cockpit Security** | `ss -tln` checking `:9090` | `127.0.0.1` or `[::1]` (Local only) | Public 0.0.0.0 exposure |
| **SSL Certificates** | `openssl x509 -enddate -noout` | > 30 days remaining | Warning (< 30d), Critical (< 14d) |

---

## 📂 Project Structure

```text
status.abhrankan.duckdns.org/
├── bin/
│   ├── abhrankan-status         # Telemetry collector, cert auditor & HTML/JSON renderer
│   └── abhrankan-domain         # CLI manager for certificate domain inventory
├── nginx/
│   └── status.conf              # Production Nginx reverse-proxy & security configuration
├── systemd/
│   ├── abhrankan-status.service # Oneshot systemd execution unit
│   └── abhrankan-status.timer   # 5-minute recurring systemd timer
├── config/
│   └── domains.conf.example     # Template for monitored SSL certificate domains
├── install.sh                   # Automated one-step deployment script
├── LICENSE                      # MIT License
└── README.md                    # Project documentation
```

---

## 🛠️ CLI Domain Manager (`abhrankan-domain`)

A dedicated helper utility manages the certificate domain inventory (`/etc/abhrankan/domains.conf`):

```bash
# List all actively monitored certificate domains
sudo abhrankan-domain list

# Add a domain to the monitor (e.g. your new forensic portal)
sudo abhrankan-domain add forensic.dpdns.org
sudo abhrankan-domain add pixel.forensic.dpdns.org

# Remove a domain from monitoring
sudo abhrankan-domain remove old-domain.example.com
```

---

## 🚀 Installation & Deployment

### Quick Install (Single Command)

Clone the repository on your Linux server and run the automated installer:

```bash
git clone https://github.com/Abhrankan-Chakrabarti/status.abhrankan.duckdns.org.git
cd status.abhrankan.duckdns.org
sudo ./install.sh
```

### Manual Step-by-Step Setup

1. **Install Binaries**:
   ```bash
   sudo cp bin/abhrankan-status /usr/local/bin/
   sudo cp bin/abhrankan-domain /usr/local/bin/
   sudo chmod +x /usr/local/bin/abhrankan-status /usr/local/bin/abhrankan-domain
   ```

2. **Initialize Monitored Domains**:
   ```bash
   sudo mkdir -p /etc/abhrankan
   sudo cp config/domains.conf.example /etc/abhrankan/domains.conf
   sudo chmod 600 /etc/abhrankan/domains.conf
   ```

3. **Install & Enable Systemd Timer**:
   ```bash
   sudo cp systemd/abhrankan-status.* /etc/systemd/system/
   sudo systemctl daemon-reload
   sudo systemctl enable --now abhrankan-status.timer
   ```

4. **Verify Timer**:
   ```bash
   systemctl list-timers --all | grep abhrankan-status
   ```

5. **Deploy Nginx Configuration**:
   ```bash
   sudo cp nginx/status.conf /etc/nginx/conf.d/
   # Generate your HTTP basic auth credentials
   sudo htpasswd -c /etc/nginx/status.htpasswd admin
   sudo nginx -t && sudo systemctl reload nginx
   ```

---

## 📊 JSON Output Specification (`/status.json`)

The collector publishes a machine-readable JSON status payload to `/status.json` on every run:

```json
{
  "generated": "2026-10-20 17:52:23 UTC",
  "host": "ip-172-31-77-184",
  "overall": "healthy",
  "nginx": "active",
  "cockpit_socket": "active",
  "nginx_ports": "present",
  "cockpit_port": "present",
  "cockpit_bind": "127.0.0.1:9090",
  "cockpit_bind_status": "healthy",
  "public_ip": "34.196.68.48",
  "certificates": {
    "abhrankan.duckdns.org": { "days": 82, "status": "healthy" },
    "status.abhrankan.duckdns.org": { "days": 82, "status": "healthy" },
    "forensic.dpdns.org": { "days": 89, "status": "healthy" },
    "pixel.forensic.dpdns.org": { "days": 89, "status": "healthy" }
  },
  "disk": "9.4G used / 30G (32%)",
  "memory": "512M used / 1.9G",
  "load": "0.04 / 0.08 / 0.02",
  "uptime": "up 3 weeks, 4 days"
}
```

---

## 👨‍💻 Author & Maintainer

**Abhrankan Chakrabarti**
- **LinkedIn**: [Abhrankan Chakrabarti](https://www.linkedin.com/in/abhrankan-chakrabarti-159460214/)
- **GitHub**: [@Abhrankan-Chakrabarti](https://github.com/Abhrankan-Chakrabarti)
- **Email**: [abhrankan@gmail.com](mailto:abhrankan@gmail.com)

---

## 📄 License

Distributed under the **MIT License**. See [`LICENSE`](LICENSE) for more details.
