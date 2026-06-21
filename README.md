# Solana Trading Bot Skill

A production-ready Claude Code / Codex skill for building, deploying, and managing automated trading bots on Solana.

**Part of the [Solana AI Kit](https://github.com/solanabr/solana-ai-kit) ecosystem.**

## What This Skill Does

Turns any coding AI agent into an expert Solana trading bot builder. Covers the full lifecycle:

- **Strategy design** — templates for grid, DCA, scalping, trend-following
- **Execution** — Jupiter swap integration, order management
- **Risk management** — position sizing, stop-loss, circuit breakers
- **Monitoring** — real-time price feeds, PnL tracking, alerts
- **Deployment** — VPS setup, systemd services, logging, backup

## Quick Start

```bash
git clone https://github.com/solanabr/solana-trading-skill
cd solana-trading-skill
./install.sh
```

Or add as AI Kit submodule:

```bash
cd solana-ai-kit
git submodule add https://github.com/solanabr/solana-trading-skill ext/solana-trading
```

## Skill Structure

```
solana-trading-skill/
├── SKILL.md                    # Entry point — progressive loading hub
├── skill/
│   ├── trading-framework.md    # Core architecture overview
│   ├── strategy-templates.md   # Ready-to-use strategy patterns
│   ├── jupiter-execution.md    # Jupiter swap integration
│   ├── risk-management.md      # Position sizing, SL/TP, circuit breakers
│   ├── monitoring-alerts.md    # Price feeds, PnL tracking, Telegram alerts
│   └── deployment-ops.md       # VPS, systemd, logging, backup
├── agents/
│   └── trading-agent.md        # Dedicated trading agent config
├── commands/
│   └── trading-commands.md     # Workflow commands
├── install.sh                  # Automated install script
└── README.md                   # This file
```

## Requirements

- Python 3.10+
- A Solana RPC endpoint (Helius, QuickNode, or public)
- Jupiter API (`https://quote-api.jup.ag/v6`)
- (Optional) Telegram bot token for alerts

## Sponsors

Built for the **Superteam Brasil** bounty program.
