# Trading Workflow Commands

Slash-command style workflows for common trading bot tasks.

## Commands

### `/build-bot <strategy> <tokens> <budget>`

Generate a complete trading bot for a strategy.

```
> /build-bot grid SOL/USDC 100
→ Creates grid_bot.py with 10 levels, $100 budget
→ Generates config.yaml
→ Outputs systemd service file
```

### `/backtest <strategy> <days> <token>`

Backtest a strategy against historical data.

```
> /backtest scalping 30 SOL/USDC
→ Downloads 30 days of price data
→ Runs scalping strategy simulation
→ Reports: WR, PnL, Sharpe ratio
```

### `/risk-check <config>`

Review a bot's risk configuration for safety.

```
> /risk-check config.yaml
→ Validates all risk parameters
→ Flags dangerous settings
→ Suggests safer alternatives
```

### `/deploy <path>`

Deploy a trading bot to production.

```
> /deploy ./my-bot/
→ Creates systemd service
→ Sets up log rotation
→ Configures backup cron
→ Tests RPC connection
```
