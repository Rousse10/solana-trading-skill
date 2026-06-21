# Solana Trading Bot Skill

> Build production-grade trading bots on Solana. Strategy templates, Jupiter execution, risk management, monitoring, and deployment.

## When to Load This Skill

Load when the user asks to:
- "Build a trading bot for Solana"
- "Create a DCA/grid/scalping bot"
- "Set up automated trading on Jupiter"
- "Monitor my Solana positions"
- "Deploy a trading bot to production"

## Skill Map

```
┌──────────────────────────────────────────────────────────────┐
│                  solana-trading-skill (hub)                   │
│                                                              │
│  ┌──────────────────┐  ┌──────────────────┐                  │
│  │  strategy-        │  │  jupiter-        │                  │
│  │  templates.md     │  │  execution.md    │                  │
│  │  ─ Grid / DCA     │  │  ─ Swap quotes   │                  │
│  │  ─ Scalping       │  │  ─ Route opt.    │                  │
│  │  ─ Trend follow   │  │  ─ Slippage mgt  │                  │
│  └──────────────────┘  └──────────────────┘                  │
│                                                              │
│  ┌──────────────────┐  ┌──────────────────┐                  │
│  │  risk-            │  │  monitoring-     │                  │
│  │  management.md    │  │  alerts.md       │                  │
│  │  ─ Position size  │  │  ─ Price feeds   │                  │
│  │  ─ SL/TP          │  │  ─ PnL tracking  │                  │
│  │  ─ Circuit break  │  │  ─ Telegram bot  │                  │
│  └──────────────────┘  └──────────────────┘                  │
│                                                              │
│  ┌──────────────────────────────────────────┐                │
│  │  deployment-ops.md                        │                │
│  │  ─ VPS setup, systemd, logging, backup   │                │
│  └──────────────────────────────────────────┘                │
└──────────────────────────────────────────────────────────────┘
```

## Files

- `skill/trading-framework.md` — Core architecture: components, data flow, stack choice
- `skill/strategy-templates.md` — Ready-to-use strategy code patterns
- `skill/jupiter-execution.md` — Jupiter API swap integration
- `skill/risk-management.md` — Position sizing, SL/TP, circuit breakers
- `skill/monitoring-alerts.md` — Real-time monitoring and alerting
- `skill/deployment-ops.md` — Production deployment guides

## Core Stack Recommendation

| Component | Choice | Rationale |
|-----------|--------|-----------|
| Runtime | Python 3.10+ | async/await, rich ecosystem |
| RPC | Helius or QuickNode | 10+ req/s, WebSocket support |
| DEX | Jupiter | Best route aggregation |
| Data | WebSocket + REST | Real-time + historical |
| Storage | SQLite | Local, zero-dependency |
| Alerts | Telegram | Simple API, push notifications |
| Hosting | VPS (2GB RAM min) | 24/7 uptime, low latency |
