# Strategy Templates

Ready-to-use strategy implementations for Solana trading bots. Each includes entry/exit logic and risk parameters.

## 1. Grid Trading Strategy

Buys low and sells high within a price range. Most effective in ranging markets.

```python
# strategies/grid.py
from dataclasses import dataclass

@dataclass
class GridConfig:
    lower_price: float      # Bottom of grid
    upper_price: float      # Top of grid  
    grid_levels: int = 10   # Number of grid lines
    investment_usd: float = 100
    
class GridStrategy:
    """Mean-reversion grid trading on Solana DEX pairs."""
    
    def __init__(self, config: GridConfig):
        self.config = config
        self.grid_spacing = (config.upper_price - config.lower_price) / config.grid_levels
        self._build_grid()
    
    def _build_grid(self):
        """Create buy/sell price levels."""
        self.levels = [
            self.config.lower_price + i * self.grid_spacing 
            for i in range(self.config.grid_levels + 1)
        ]
        self.buy_levels = self.levels[:-1]  # Buy POINTS (not all at once)
        self.sell_levels = self.levels[1:]  # Sell points
    
    async def evaluate(self, current_price: float, position_value: float):
        """Return buy/sell orders to place."""
        orders = []
        for i, level in enumerate(self.buy_levels):
            if current_price <= level and position_value < self.config.investment_usd:
                order_size = self.config.investment_usd / self.config.grid_levels
                orders.append({"side": "buy", "price": level, "size": order_size})
        for i, level in enumerate(self.sell_levels):
            if current_price >= level and position_value > 0:
                orders.append({"side": "sell", "price": level, "size": position_value * 0.5})
        return orders
```

**Parameters to tune:** `grid_levels` (more = finer but more fees), `lower/upper` (wider = safer but lower ROI)

---

## 2. DCA (Dollar Cost Average) Strategy

Enters a position gradually over time. Reduces impact of volatility.

```python
# strategies/dca.py
from datetime import datetime, timedelta

class DCAStrategy:
    """Time-based dollar cost averaging."""
    
    def __init__(self, token_mint: str, total_investment: float, 
                 num_intervals: int = 10, interval_minutes: int = 60):
        self.token = token_mint
        self.total = total_investment
        self.num = num_intervals
        self.interval = timedelta(minutes=interval_minutes)
        self.amount_per = total_investment / num_intervals
        self.last_buy = datetime.min
    
    async def should_buy(self, now: datetime) -> tuple[bool, float]:
        if now - self.last_buy >= self.interval and self.num > 0:
            return True, self.amount_per
        return False, 0
```

**Parameters:** `interval_minutes` (tighter = more trades), `num_intervals` (total entries)

---

## 3. Scalping Strategy

Quick entries and exits capturing small price moves. High frequency, tight stops.

```python
# strategies/scalping.py
class ScalpingStrategy:
    """
    Captures micro-trends on 1m-5m timeframes.
    Uses RSI + moving average crossover for entry.
    """
    
    def __init__(self):
        self.rsi_period = 14
        self.rsi_oversold = 35
        self.rsi_overbought = 65
        self.ema_fast = 9
        self.ema_slow = 21
        self.stop_loss_pct = 0.65
        self.take_profit_pct = 1.3
    
    async def analyze(self, prices: list[float]) -> dict:
        """Analyze price data and return signal."""
        if len(prices) < self.ema_slow:
            return {"signal": "hold", "confidence": 0}
        
        # Calculate indicators
        rsi = self._rsi(prices)
        ema9 = self._ema(prices, 9)
        ema21 = self._ema(prices, 21)
        current = prices[-1]
        
        # Trend direction
        trend_up = ema9 > ema21
        trend_down = ema9 < ema21
        
        # Entry conditions
        if trend_up and rsi < self.rsi_oversold:
            return {
                "signal": "buy",
                "confidence": 0.7,
                "reason": f"Trend up + RSI {rsi:.1f} oversold",
                "sl": current * (1 - self.stop_loss_pct / 100),
                "tp": current * (1 + self.take_profit_pct / 100)
            }
        elif trend_down and rsi > self.rsi_overbought:
            return {
                "signal": "sell",
                "confidence": 0.7,
                "reason": f"Trend down + RSI {rsi:.1f} overbought"
            }
        
        return {"signal": "hold", "confidence": 0}
    
    def _rsi(self, prices: list[float]) -> float:
        gains = losses = 0
        for i in range(1, min(self.rsi_period + 1, len(prices))):
            diff = prices[-i] - prices[-i-1]
            if diff > 0: gains += diff
            else: losses += abs(diff)
        if losses == 0: return 100
        rs = gains / max(losses, 0.001)
        return 100 - (100 / (1 + rs))
    
    def _ema(self, prices: list[float], period: int) -> float:
        k = 2 / (period + 1)
        ema = sum(prices[:period]) / period
        for price in prices[period:]:
            ema = price * k + ema * (1 - k)
        return ema
```

**Parameters:** `rsi_oversold` (lower = harder to trigger), `stop_loss_pct`, `take_profit_pct`

---

## 4. Trend Following Strategy

Trades with the prevailing trend. Uses multiple timeframe confirmation.

```python
# strategies/trend.py
class TrendFollowingStrategy:
    """
    Multi-timeframe trend follower.
    Higher TF for direction, lower TF for entry.
    """
    
    def __init__(self):
        self.high_tf = 60     # 1h for direction
        self.low_tf = 5       # 5m for entry
        self.adx_threshold = 25  # Minimum trend strength
        self.lookback = 20
    
    async def get_trend(self, prices_high: list, prices_low: list) -> dict:
        """Determine trend and generate signal."""
        high_trend = self._determine_trend(prices_high)
        low_setup = self._entry_setup(prices_low)
        
        if high_trend == "bull" and low_setup["entry"] == "long":
            return {"signal": "buy", "confidence": 0.8, "timeframe": "5m on 1h bull"}
        elif high_trend == "bear" and low_setup["entry"] == "short":
            return {"signal": "sell", "confidence": 0.8, "timeframe": "5m on 1h bear"}
        
        return {"signal": "hold", "confidence": 0.3}
    
    def _determine_trend(self, prices):
        if len(prices) < 2: return "neutral"
        ema20 = self._ema(prices[-20:], 20) if len(prices) >= 20 else sum(prices)/len(prices)
        ema50 = self._ema(prices[-50:], 50) if len(prices) >= 50 else sum(prices)/len(prices)
        if ema20 > ema50 * 1.01: return "bull"
        if ema20 < ema50 * 0.99: return "bear"
        return "neutral"
    
    def _entry_setup(self, prices):
        if len(prices) < 3: return {"entry": False}
        # Bullish: higher low, higher high
        bullish = prices[-1] > prices[-2] > prices[-3]
        bearish = prices[-1] < prices[-2] < prices[-3]
        return {"entry": bullish or bearish, "direction": "long" if bullish else "short"}
    
    def _ema(self, prices, period):
        k = 2 / (period + 1)
        ema = sum(prices[:period]) / period
        for price in prices[period:]:
            ema = price * k + ema * (1 - k)
        return ema
```

---

## Choosing a Strategy

| Strategy | Best Market | Win Rate | Frequency | Complexity |
|----------|-------------|----------|-----------|------------|
| Grid | Ranging | 60-75% | High | Low |
| DCA | Any (long-term) | 80-90% | Low | Minimal |
| Scalping | Trending | 45-55% | Very high | Medium |
| Trend Follow | Strong trend | 40-50% | Low | Medium |

**Recommendation:** Start with Grid or DCA. They're simpler and more forgiving. Move to scalping/trend once you have real PnL history.
