# Deployment & Operations

Production deployment guide for Solana trading bots.

## 1. VPS Setup

### Minimum Requirements

| Spec | Minimum | Recommended |
|------|---------|-------------|
| CPU | 1 vCPU | 2 vCPU |
| RAM | 1 GB | 2 GB |
| Disk | 10 GB SSD | 20 GB SSD |
| OS | Ubuntu 22.04 | Ubuntu 24.04 |
| Network | 100 Mbps | 1 Gbps |

### Initial Setup

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Python 3.10+
sudo apt install -y python3 python3-pip python3-venv git

# Install Solana CLI (for keypair management)
sh -c "$(curl -sSfL https://release.anza.xyz/v1.18.26/install)"
export PATH="$HOME/.local/share/solana/install/active_release/bin:$PATH"

# Create bot user
sudo useradd -m -s /bin/bash trader
sudo usermod -aG sudo trader
```

## 2. Project Setup

```bash
# Clone and setup
git clone https://github.com/your-org/solana-trading-bot.git
cd solana-trading-bot

# Virtual environment
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### requirements.txt

```
aiohttp>=3.9.0
solders>=0.21.0
solana>=0.34.0
base58>=2.1.0
```

## 3. Systemd Service

```ini
# /etc/systemd/system/trading-bot.service
[Unit]
Description=Solana Trading Bot
After=network.target network-online.target
Wants=network-online.target

[Service]
Type=simple
User=trader
WorkingDirectory=/home/trader/solana-trading-bot
Environment=PATH=/home/trader/solana-trading-bot/venv/bin:/usr/local/bin:/usr/bin
Environment=PYTHONUNBUFFERED=1
ExecStart=/home/trader/solana-trading-bot/venv/bin/python main.py
Restart=always
RestartSec=10
StartLimitIntervalSec=300
StartLimitBurst=5

# Security
NoNewPrivileges=true
ProtectSystem=strict
ReadWritePaths=/home/trader/solana-trading-bot/data
PrivateTmp=true

[Install]
WantedBy=multi-user.target
```

```bash
# Enable and start
sudo systemctl daemon-reload
sudo systemctl enable trading-bot
sudo systemctl start trading-bot

# Check status
sudo systemctl status trading-bot

# View logs
sudo journalctl -u trading-bot -f
```

## 4. Logging

```python
# logging_config.py
import logging
import logging.handlers
import os

def setup_logging(log_dir: str = "logs"):
    """Configure production logging with rotation."""
    os.makedirs(log_dir, exist_ok=True)
    
    logger = logging.getLogger("trading_bot")
    logger.setLevel(logging.INFO)
    
    # Rotating file handler — 10MB per file, keep 10 backups
    handler = logging.handlers.RotatingFileHandler(
        f"{log_dir}/bot.log",
        maxBytes=10_000_000,
        backupCount=10
    )
    formatter = logging.Formatter(
        '%(asctime)s | %(levelname)-8s | %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )
    handler.setFormatter(formatter)
    logger.addHandler(handler)
    
    # Also log errors separately
    err_handler = logging.handlers.RotatingFileHandler(
        f"{log_dir}/error.log",
        maxBytes=10_000_000,
        backupCount=5
    )
    err_handler.setLevel(logging.ERROR)
    err_handler.setFormatter(formatter)
    logger.addHandler(err_handler)
    
    return logger
```

## 5. Backup Strategy

```bash
#!/bin/bash
# backup.sh — Run daily via cron (0 3 * * *)

BACKUP_DIR="/home/trader/backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
mkdir -p "$BACKUP_DIR"

# Backup trade database
cp /home/trader/solana-trading-bot/data/trades.db \
   "$BACKUP_DIR/trades_$TIMESTAMP.db"

# Backup configuration
cp /home/trader/solana-trading-bot/config.yaml \
   "$BACKUP_DIR/config_$TIMESTAMP.yaml"

# Keep only last 30 days of backups
find "$BACKUP_DIR" -name "*.db" -mtime +30 -delete
find "$BACKUP_DIR" -name "*.yaml" -mtime +30 -delete

echo "Backup completed: $TIMESTAMP"
```

```bash
# Install backup cron
crontab -l | { cat; echo "0 3 * * * /home/trader/solana-trading-bot/scripts/backup.sh"; } | crontab -
```

## 6. Security Checklist

- [ ] **Private key stored in environment variable or encrypted config**, never in code
- [ ] **VPS firewall**: only expose SSH + any dashboard port
- [ ] **Fail2ban** for SSH protection
- [ ] **Regular updates**: `sudo apt update && sudo apt upgrade`
- [ ] **Read-only filesystem** for non-data directories (already in systemd config above)
- [ ] **Separate trading wallet** — never use your main wallet for the bot
- [ ] **Rate limiting** on RPC calls to avoid IP bans
- [ ] **Telegram alerts** for crashes or critical errors

## 7. Monitoring Commands

```bash
# Live log tail
journalctl -u trading-bot -f --since "5 min ago"

# Last 50 errors
journalctl -u trading-bot -p err --no-pager | tail -50

# Process health
ps aux | grep trading-bot | grep -v grep

# Resource usage
top -b -n 1 -p $(pgrep -f trading-bot)

# Trade count today
grep -c "$(date +%Y-%m-%d)" logs/bot.log
```
