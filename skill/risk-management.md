# Risk Management

Protect capital. Every trade should pass through risk gates before execution.

## Core Risk Components

### 1. Position Sizing

The single most important risk control. Never risk more than you're willing to lose on one trade.

```python
class PositionSizer:
    """
    Calculates safe position sizes using multiple models.
    """
    
    def __init__(self, balance: float, max_risk_per_trade_pct: float = 2.0):
        self.balance = balance
        self.max_risk = max_risk_per_trade_pct / 100
        self.active_positions = []
    
    def kelly_sizing(self, win_rate: float, avg_win: float, 
                     avg_loss: float, bankroll: float) -> float:
        """
        Kelly Criterion: f* = (p * b - q) / b
        Where: p = win prob, q = loss prob, b = win/loss ratio
        """
        if avg_loss == 0:
            return 0
        b = avg_win / abs(avg_loss)
        q = 1 - win_rate
        kelly = (win_rate * b - q) / b
        # Use fractional Kelly (25%) for safety
        return max(0, min(bankroll * 0.25 * kelly, bankroll * 0.1))
    
    def fixed_fractional(self, confidence: float) -> float:
        """Risk a fixed percentage of balance, scaled by signal confidence."""
        risk_amount = self.balance * self.max_risk
        position = risk_amount * confidence
        # Never exceed 10% of balance in a single position
        return min(position, self.balance * 0.1)
    
    def can_open(self, size_usd: float) -> tuple[bool, str]:
        total_exposure = sum(p["size"] for p in self.active_positions)
        if total_exposure + size_usd > self.balance * 0.5:
            return False, f"Total exposure {total_exposure + size_usd:.2f} > 50% balance"
        return True, "OK"
```

### 2. Stop Loss & Take Profit

```python
class ExitManager:
    """Dynamic stop-loss and take-profit management."""
    
    def __init__(self, 
                 stop_loss_pct: float = 2.0,
                 take_profit_pct: float = 4.0,
                 trailing_stop_pct: float = 0.5):
        self.sl_pct = stop_loss_pct / 100
        self.tp_pct = take_profit_pct / 100
        self.trailing_pct = trailing_stop_pct / 100
        self._highest_price = {}
    
    def calculate_levels(self, entry_price: float, side: str) -> dict:
        """Calculate initial SL and TP levels."""
        if side == "buy":
            return {
                "stop_loss": entry_price * (1 - self.sl_pct),
                "take_profit": entry_price * (1 + self.tp_pct)
            }
        else:
            return {
                "stop_loss": entry_price * (1 + self.sl_pct),
                "take_profit": entry_price * (1 - self.tp_pct)
            }
    
    def update_trailing(self, token: str, current_price: float, 
                        entry_price: float, side: str) -> float | None:
        """
        Update trailing stop. Returns new SL price if tightened, None otherwise.
        """
        if token not in self._highest_price:
            self._highest_price[token] = entry_price
        
        prev_high = self._highest_price[token]
        
        if side == "buy":
            self._highest_price[token] = max(prev_high, current_price)
            new_sl = self._highest_price[token] * (1 - self.trailing_pct)
        else:
            self._highest_price[token] = min(prev_high, current_price)
            new_sl = self._highest_price[token] * (1 + self.trailing_pct)
        
        # Only return if trailing stop has tightened (moved up for buys)
        return new_sl
```

### 3. Circuit Breaker

```python
class CircuitBreaker:
    """
    Automatic trading stop when losses exceed thresholds.
    Resets daily or manually.
    """
    
    def __init__(self):
        self.daily_start_balance = 0
        self.current_balance = 0
        self.max_daily_loss_pct = 10.0      # Stop trading at -10%
        self.max_daily_trades = 50           # Hard cap on trade count
        self.consecutive_losses = 0
        self.max_consecutive_losses = 5      # Pause after 5 losses in a row
        self.trade_count = 0
        self._stopped = False
        self._stop_reason = ""
    
    def check(self, current_balance: float) -> tuple[bool, str]:
        """
        Check all circuit breakers.
        Returns (trading_allowed, reason).
        """
        if self._stopped:
            return False, self._stop_reason
        
        # Daily loss limit
        if self.daily_start_balance > 0:
            loss_pct = ((current_balance - self.daily_start_balance) 
                       / self.daily_start_balance * 100)
            if loss_pct <= -self.max_daily_loss_pct:
                self._stopped = True
                self._stop_reason = f"Daily loss limit: {loss_pct:.1f}%"
                return False, self._stop_reason
        
        # Trade count
        if self.trade_count >= self.max_daily_trades:
            self._stopped = True
            self._stop_reason = f"Max daily trades: {self.trade_count}"
            return False, self._stop_reason
        
        # Consecutive losses
        if self.consecutive_losses >= self.max_consecutive_losses:
            self._stopped = True
            self._stop_reason = f"Consecutive losses: {self.consecutive_losses}"
            return False, self._stop_reason
        
        return True, "OK"
    
    def reset_daily(self, balance: float):
        """Reset daily counters."""
        self.daily_start_balance = balance
        self.trade_count = 0
        self.consecutive_losses = 0
        self._stopped = False
        self._stop_reason = ""
```

### 4. Portfolio Risk

```python
class PortfolioRiskManager:
    """
    Manages risk across the entire portfolio, not per-position.
    """
    
    def __init__(self):
        self.max_positions = 5               # Max concurrent positions
        self.max_per_token_pct = 20.0        # Max 20% in one token
        self.max_sector_pct = 40.0           # Max 40% in one sector (e.g., memecoins)
        self.min_sol_balance = 0.1           # Keep 0.1 SOL for fees
    
    def check_allocation(self, token: str, sector: str, 
                         amount_usd: float, balance: float) -> tuple[bool, str]:
        """
        Check if new position fits within portfolio limits.
        """
        # Min SOL check
        if amount_usd > balance - self.min_sol_balance * 100:  # rough SOL price
            return False, "Need to keep SOL for gas"
        
        return True, "OK"
```

## Risk Rules Summary

| Rule | Default | Aggressive | Conservative |
|------|---------|------------|-------------|
| Max position size | 10% of balance | 20% | 5% |
| Max positions | 5 | 10 | 3 |
| Stop loss | 2% | 3-5% | 1% |
| Daily loss limit | 10% | 15% | 5% |
| Max daily trades | 50 | 100 | 20 |
| Max consecutive losses | 5 | 8 | 3 |
| Trailing stop | 0.5-1% | 2% | 0.3% |

> **Golden rule:** Never increase risk after a loss. After 3 consecutive losses, halve your position size for the next 5 trades.
