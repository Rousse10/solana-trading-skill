# Trading Bot Framework — Architecture

The core architecture for a Solana trading bot. Every component is modular — swap out implementations without touching strategy logic.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│                      Strategy Engine                      │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │  Signal Gen   │  │  Risk Check  │  │  Order Mgr   │   │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘   │
│         │                 │                 │            │
└─────────┼─────────────────┼─────────────────┼────────────┘
          │                 │                 │
┌─────────▼─────────────────▼─────────────────▼────────────┐
│                     Data Layer                             │
│  ┌─────────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │ Price Feeds │  │   On-chain   │  │   History Store  │  │
│  │ (WS + REST) │  │ (token acc.) │  │    (SQLite)      │  │
│  └─────────────┘  └──────────────┘  └──────────────────┘  │
└───────────────────────────────────────────────────────────┘
```

## Core Components

### 1. Data Layer

```python
# data_feed.py — WebSocket + REST price feed
import asyncio
import aiohttp
import json
import sqlite3
from datetime import datetime

class SolanaDataFeed:
    """Unified data feed with automatic failover."""
    
    def __init__(self, rpc_url: str, ws_url: str = None):
        self.rpc_url = rpc_url
        self.ws_url = ws_url or rpc_url.replace("https://", "wss://")
        self._prices = {}
        self._running = False
        
    async def get_token_price(self, mint: str) -> float:
        """Get current USD price for a token via Jupiter price API."""
        url = f"https://price.jup.ag/v6/price?ids={mint}"
        async with aiohttp.ClientSession() as session:
            async with session.get(url) as resp:
                data = await resp.json()
                return data["data"][mint]["price"]
    
    async def start_price_stream(self, tokens: list[str]):
        """Open WebSocket stream for real-time prices."""
        async with aiohttp.ClientSession() as session:
            async with session.ws_connect(self.ws_url) as ws:
                sub = {
                    "jsonrpc": "2.0",
                    "id": 1,
                    "method": "slotSubscribe"
                }
                await ws.send_json(sub)
                self._running = True
                async for msg in ws:
                    if msg.type == aiohttp.WSMsgType.TEXT:
                        data = json.loads(msg.data)
                        # Process slot updates
```

### 2. Strategy Engine

```python
# strategy.py — Abstract strategy interface
from abc import ABC, abstractmethod
from dataclasses import dataclass
from enum import Enum

class Signal(Enum):
    BUY = "buy"
    SELL = "sell"
    HOLD = "hold"

@dataclass
class MarketData:
    token: str
    price: float
    timestamp: float
    volume_24h: float = 0

@dataclass
class SignalResult:
    signal: Signal
    confidence: float  # 0.0 to 1.0
    reason: str
    metadata: dict = None

class TradingStrategy(ABC):
    """Base class for all trading strategies."""
    
    def __init__(self, config: dict):
        self.config = config
        self.position = 0
        self.entry_price = 0
    
    @abstractmethod
    async def generate_signal(self, data: MarketData) -> SignalResult:
        """Generate trading signal from market data."""
        pass
    
    @abstractmethod
    async def should_exit(self, data: MarketData) -> tuple[bool, str]:
        """Check exit conditions. Returns (should_exit, reason)."""
        pass
```

### 3. Risk Manager

```python
# risk.py — Position sizing and risk controls
from dataclasses import dataclass

@dataclass
class RiskConfig:
    max_position_size_usd: float = 100
    max_positions: int = 3
    stop_loss_pct: float = 2.0
    take_profit_pct: float = 4.0
    daily_loss_limit_pct: float = 10.0
    max_trades_per_day: int = 20

class RiskManager:
    """Validates trades against risk rules before execution."""
    
    def __init__(self, config: RiskConfig):
        self.config = config
        self.daily_pnl = 0.0
        self.daily_trades = 0
        self.active_positions = []
    
    def can_enter(self, size_usd: float) -> tuple[bool, str]:
        if self.daily_trades >= self.config.max_trades_per_day:
            return False, "Daily trade limit reached"
        if len(self.active_positions) >= self.config.max_positions:
            return False, "Max concurrent positions reached"
        if size_usd > self.config.max_position_size_usd:
            return False, f"Position ${size_usd:.2f} exceeds max ${self.config.max_position_size_usd}"
        if self.daily_pnl <= -self.config.daily_loss_limit_pct * 10:  # simplified
            return False, "Daily loss limit hit — circuit breaker"
        return True, "OK"
    
    def calculate_position_size(self, confidence: float, balance: float) -> float:
        """Kelly-approximate position sizing."""
        base = balance * 0.1  # 10% of balance per position max
        return base * confidence
```

### 4. Order Execution

```python
# execution.py — Jupiter swap execution
import aiohttp
from solana.rpc.async_api import AsyncClient
from solders.keypair import Keypair

class JupiterExecutor:
    """Executes trades via Jupiter aggregator."""
    
    def __init__(self, private_key: str, rpc_url: str):
        self.wallet = Keypair.from_base58_string(private_key)
        self.client = AsyncClient(rpc_url)
        self.quote_url = "https://quote-api.jup.ag/v6"
    
    async def swap(self, 
                   input_mint: str, 
                   output_mint: str, 
                   amount: int, 
                   slippage_bps: int = 100) -> dict:
        """Execute a swap via Jupiter."""
        # 1. Get quote
        quote = await self._get_quote(input_mint, output_mint, amount, slippage_bps)
        # 2. Get swap transaction
        swap_tx = await self._get_swap_instructions(quote)
        # 3. Sign and send
        txid = await self._sign_and_send(swap_tx)
        return {"txid": txid, "input_amount": amount, "output_amount": quote["outAmount"]}
    
    async def _get_quote(self, input_mint, output_mint, amount, slippage_bps):
        params = {
            "inputMint": input_mint,
            "outputMint": output_mint,
            "amount": amount,
            "slippageBps": slippage_bps
        }
        async with aiohttp.ClientSession() as session:
            async with session.get(f"{self.quote_url}/quote", params=params) as resp:
                return await resp.json()
```

### 5. Monitoring & Persistence

```python
# monitor.py — PnL tracking and position persistence
import sqlite3
import json
from datetime import datetime

class TradeDB:
    """SQLite-backed trade log and position tracker."""
    
    def __init__(self, path: str = "trades.db"):
        self.conn = sqlite3.connect(path)
        self._init_db()
    
    def _init_db(self):
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS trades (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp TEXT,
                token TEXT,
                side TEXT,
                entry_price REAL,
                exit_price REAL,
                size REAL,
                pnl REAL,
                pnl_pct REAL,
                exit_reason TEXT,
                txid TEXT
            )
        """)
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS positions (
                token TEXT PRIMARY KEY,
                side TEXT,
                entry_price REAL,
                size REAL,
                opened_at TEXT
            )
        """)
        self.conn.commit()
```

## Default Stack

| Layer | Choice | Rationale |
|-------|--------|-----------|
| Async HTTP | aiohttp | WebSocket + REST in one library |
| Solana SDK | solders | Fast, modern Python bindings |
| RPC | Helius | 10 req/s for free, WebSocket |
| DEX | Jupiter | Best route aggregation |
| DB | SQLite | Zero deps, single file |
| Host | Linux VPS | systemd, cron, 24/7 |
