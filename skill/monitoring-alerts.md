# Monitoring & Alerts

Real-time monitoring for your trading bot. Track positions, PnL, and receive alerts.

## 1. Price Monitoring

```python
# monitor/price_feeds.py
import asyncio
import aiohttp
import json
from collections import deque

class PriceMonitor:
    """
    Real-time price tracking via WebSocket + REST fallback.
    Tracks multiple tokens and triggers alerts on thresholds.
    """
    
    def __init__(self, rpc_ws: str, tokens: list[str]):
        self.ws_url = rpc_ws
        self.tokens = tokens
        self.prices = {t: deque(maxlen=100) for t in tokens}
        self.alerts = []
    
    async def stream(self):
        """Continuous WebSocket price feed."""
        async with aiohttp.ClientSession() as session:
            async with session.ws_connect(self.ws_url) as ws:
                # Subscribe to account updates for token accounts
                for token in self.tokens:
                    sub = {
                        "jsonrpc": "2.0",
                        "id": 1,
                        "method": "accountSubscribe",
                        "params": [token, {"commitment": "confirmed"}]
                    }
                    await ws.send_json(sub)
                
                async for msg in ws:
                    if msg.type == aiohttp.WSMsgType.TEXT:
                        data = json.loads(msg.data)
                        yield data
    
    async def get_price_jup(self, token_mint: str) -> float:
        """Price lookup via Jupiter price API (REST fallback)."""
        url = f"https://price.jup.ag/v6/price?ids={token_mint}"
        async with aiohttp.ClientSession() as session:
            async with session.get(url) as resp:
                data = await resp.json()
                return data["data"][token_mint]["price"]
```

## 2. PnL Tracking

```python
# monitor/pnl_tracker.py
import sqlite3
from datetime import datetime, timezone

class PnLTracker:
    """
    Persistent trade journal with PnL calculations.
    """
    
    def __init__(self, db_path: str = "trading.db"):
        self.conn = sqlite3.connect(db_path)
        self._init_db()
    
    def _init_db(self):
        c = self.conn.cursor()
        c.executescript("""
            CREATE TABLE IF NOT EXISTS trades (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp TEXT NOT NULL,
                token TEXT NOT NULL,
                side TEXT NOT NULL,
                entry_price REAL NOT NULL,
                exit_price REAL,
                size REAL NOT NULL,
                pnl REAL,
                pnl_pct REAL,
                exit_reason TEXT,
                txid TEXT UNIQUE,
                fees REAL DEFAULT 0
            );
            CREATE TABLE IF NOT EXISTS daily_pnl (
                date TEXT PRIMARY KEY,
                total_pnl REAL DEFAULT 0,
                total_fees REAL DEFAULT 0,
                trade_count INTEGER DEFAULT 0,
                win_count INTEGER DEFAULT 0,
                loss_count INTEGER DEFAULT 0
            );
        """)
        self.conn.commit()
    
    def record_trade(self, trade: dict):
        """Record a completed trade."""
        pnl = trade.get("pnl")
        pnl_pct = trade.get("pnl_pct")
        
        c = self.conn.cursor()
        c.execute("""
            INSERT OR REPLACE INTO trades 
            (timestamp, token, side, entry_price, exit_price, size, pnl, pnl_pct, exit_reason, txid, fees)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            trade.get("timestamp", datetime.now(timezone.utc).isoformat()),
            trade["token"], trade["side"],
            trade["entry_price"], trade.get("exit_price"),
            trade["size"], pnl, pnl_pct,
            trade.get("exit_reason"), trade.get("txid"),
            trade.get("fees", 0)
        ))
        
        # Update daily stats
        self._update_daily(pnl, pnl_pct)
        self.conn.commit()
    
    def _update_daily(self, pnl: float, pnl_pct: float):
        today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
        c = self.conn.cursor()
        c.execute("""
            INSERT INTO daily_pnl (date, total_pnl, total_fees, trade_count, win_count, loss_count)
            VALUES (?, ?, 0, 1, ?, ?)
            ON CONFLICT(date) DO UPDATE SET
                total_pnl = total_pnl + ?,
                trade_count = trade_count + 1,
                win_count = win_count + ?,
                loss_count = loss_count + ?
        """, (
            today, pnl or 0,
            1 if pnl and pnl > 0 else 0,
            1 if pnl and pnl < 0 else 0,
            pnl or 0,
            1 if pnl and pnl > 0 else 0,
            1 if pnl and pnl < 0 else 0
        ))
        self.conn.commit()
    
    def get_stats(self, days: int = 7) -> dict:
        """Get trading stats for the last N days."""
        c = self.conn.cursor()
        c.execute("""
            SELECT COUNT(*), 
                   COALESCE(SUM(CASE WHEN pnl > 0 THEN 1 ELSE 0 END), 0),
                   COALESCE(SUM(pnl), 0),
                   COALESCE(SUM(fees), 0)
            FROM trades 
            WHERE timestamp >= datetime('now', ?)
        """, (f"-{days} days",))
        count, wins, pnl, fees = c.fetchone()
        
        return {
            "trades": count,
            "wins": wins,
            "losses": count - wins,
            "win_rate": round(wins / count * 100, 1) if count > 0 else 0,
            "pnl": round(pnl or 0, 4),
            "fees": round(fees or 0, 4),
            "net": round((pnl or 0) - (fees or 0), 4)
        }
```

## 3. Telegram Alerts

```python
# monitor/alerts.py
import aiohttp
import asyncio

class TelegramAlertBot:
    """
    Push notifications for trade events.
    """
    
    def __init__(self, bot_token: str, chat_id: str):
        self.api_url = f"https://api.telegram.org/bot{bot_token}/sendMessage"
        self.chat_id = chat_id
    
    async def send_trade(self, side: str, token: str, 
                          price: float, size: float):
        """Notify on new trade."""
        emoji = "🟢" if side == "buy" else "🔴"
        msg = (
            f"{emoji} **NEW {side.upper()}**\n"
            f"Token: {token}\n"
            f"Price: ${price:.4f}\n"
            f"Size: ${size:.2f}"
        )
        await self._send(msg)
    
    async def send_pnl(self, token: str, pnl: float, 
                        reason: str, balance: float):
        """Notify on trade closure."""
        emoji = "✅" if pnl > 0 else "❌"
        msg = (
            f"{emoji} **CLOSE {token}**\n"
            f"PnL: **{pnl:+.2f}$** ({pnl/balance*100:+.2f}%)\n"
            f"Reason: {reason}\n"
            f"Balance: ${balance:.2f}"
        )
        await self._send(msg)
    
    async def send_alert(self, message: str, level: str = "info"):
        """Send generic alert."""
        icons = {"info": "ℹ️", "warning": "⚠️", "critical": "🚨"}
        msg = f"{icons.get(level, 'ℹ️')} {message}"
        await self._send(msg)
    
    async def _send(self, text: str):
        payload = {
            "chat_id": self.chat_id,
            "text": text,
            "parse_mode": "Markdown"
        }
        async with aiohttp.ClientSession() as session:
            await session.post(self.api_url, json=payload)
```

## 4. Dashboard

Recommended minimal dashboard stack:

```
Telegram bot          →  Real-time trade notifications
SQLite + Python script →  Daily/weekly PnL reports
Python script          →  Export to CSV/JSON for analysis
```

For a web dashboard, the simplest approach:

```python
# monitor/dashboard.py
from http.server import HTTPServer, BaseHTTPRequestHandler
import json

class DashboardHandler(BaseHTTPRequestHandler):
    """Minimal HTTP dashboard showing bot status."""
    
    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        status = {
            "status": "running",
            "positions": len(get_active_positions()),
            "daily_pnl": get_daily_pnl(),
            "uptime_hours": get_uptime(),
        }
        self.wfile.write(json.dumps(status).encode())
```

## 5. Health Checks

Schedule these checks to run every hour:

```python
async def health_check(config: dict) -> dict:
    """Run all health checks and return status."""
    checks = {}
    
    # RPC connectivity
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(config["rpc_url"], 
                json={"jsonrpc":"2.0","id":1,"method":"getHealth"}):
                checks["rpc"] = "OK"
    except:
        checks["rpc"] = "FAIL"
    
    # Wallet balance
    try:
        balance = await get_sol_balance(config["wallet"])
        checks["balance"] = f"{balance:.2f} SOL"
        checks["low_balance"] = balance < 0.1
    except:
        checks["balance"] = "FAIL"
    
    # Position check
    active = len(get_active_positions())
    checks["positions"] = active
    
    return checks
```
