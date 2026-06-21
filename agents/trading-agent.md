# Trading Agent Configuration

A dedicated Claude Code / Codex agent for trading bot development.

## Agent Definition

```yaml
# .claude/agents/trading-agent.yaml
name: trading-engineer
model: claude-sonnet-4  # or sonnet-3.5 for complex trading logic
purpose: "Build, analyze, and deploy Solana trading bots"
skills:
  - solana-trading-skill
  - solana-dev-skill
  - sendai-skill  # For DeFi protocol integration
temperature: 0.2  # Low temp for deterministic trading logic
```

## When to Use

This agent should be invoked when the user:

1. **Wants a new strategy** — design, code, and backtest
2. **Needs risk analysis** — review existing strategy parameters
3. **Debugging bot issues** — find logical errors in trading code
4. **Deploying** — set up VPS, systemd, monitoring

## Agent Workflow

```
User request → Load trading skill → Analyze requirements
  → Generate strategy code → Risk review → Output final code
  → (Optional) Deployment instructions
```
