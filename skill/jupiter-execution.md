# Jupiter Execution

Integrate Jupiter aggregator for optimal swap execution on Solana.

## Why Jupiter

Jupiter aggregates liquidity across 30+ Solana DEXs to provide the best swap routes. Key advantages:

- **Best price discovery** — routes through Raydium, Orca, Meteora, Phoenix, and more
- **Slippage protection** — configurable tolerance with automatic fallback
- **Composable** — open API, no API key required for quotes
- **Solana-native** — single transaction, no bridging

## Core Integration

### 1. Get a Quote

```python
import aiohttp

JUPITER_QUOTE_API = "https://quote-api.jup.ag/v6"

async def get_quote(input_mint: str, output_mint: str, 
                    amount: int, slippage_bps: int = 100) -> dict:
    """
    Get best swap route from Jupiter.
    
    Args:
        input_mint: Token mint address to sell
        output_mint: Token mint address to buy
        amount: Amount in smallest units (lamports for SOL, decimals for SPL)
        slippage_bps: Slippage tolerance in basis points (100 = 1%)
    
    Returns:
        Quote with route, price impact, and fees
    """
    params = {
        "inputMint": input_mint,
        "outputMint": output_mint,
        "amount": str(amount),
        "slippageBps": slippage_bps,
        "onlyDirectRoutes": False,
        "asLegacyTransaction": False,
    }
    
    async with aiohttp.ClientSession() as session:
        async with session.get(f"{JUPITER_QUOTE_API}/quote", params=params) as resp:
            return await resp.json()
```

### 2. Execute Swap

```python
from solders.keypair import Keypair
from solders.transaction import VersionedTransaction
from solana.rpc.async_api import AsyncClient

async def execute_swap(quote: dict, wallet: Keypair, 
                       rpc_client: AsyncClient) -> str:
    """
    Execute a swap using Jupiter's swap instructions.
    
    Returns:
        Transaction signature
    """
    # Get swap instructions from Jupiter
    swap_payload = {
        "quoteResponse": quote,
        "userPublicKey": str(wallet.pubkey()),
        "wrapAndUnwrapSol": True,
        "dynamicComputeUnitLimit": True,
    }
    
    async with aiohttp.ClientSession() as session:
        async with session.post(
            "https://quote-api.jup.ag/v6/swap",
            json=swap_payload
        ) as resp:
            swap_data = await resp.json()
    
    # Deserialize and sign
    tx_bytes = bytes.fromhex(swap_data["swapTransaction"][2:])  # strip 0x
    tx = VersionedTransaction.deserialize(tx_bytes)
    tx.sign([wallet])
    
    # Send transaction
    sig = await rpc_client.send_transaction(tx)
    return sig.value
```

### 3. Slippage Management

```python
class SlippageManager:
    """
    Dynamic slippage adjustment based on market conditions.
    """
    
    def __init__(self, base_bps: int = 100, max_bps: int = 300):
        self.base = base_bps
        self.max = max_bps
        self.volatility_window = deque(maxlen=20)
    
    def calculate_slippage(self, quote: dict) -> int:
        """
        Adjust slippage based on price impact and volatility.
        
        - Low vol + low impact → use base (1%)
        - High vol + low impact → slight increase (2%)
        - High vol + high impact → max (3%)
        """
        price_impact_pct = float(quote.get("priceImpactPct", "0"))
        vol_factor = self._volatility_factor()
        
        if price_impact_pct < 0.5 and vol_factor < 0.3:
            return self.base
        elif price_impact_pct < 1.0 and vol_factor < 0.5:
            return self.base * 2
        else:
            return self.max
    
    def _volatility_factor(self) -> float:
        if len(self.volatility_window) < 2:
            return 0
        prices = list(self.volatility_window)
        changes = [abs(prices[i] - prices[i-1]) / prices[i-1] 
                  for i in range(1, len(prices))]
        return sum(changes) / len(changes)
```

### 4. Route Optimization

```python
async def find_best_route(input_mint: str, output_mint: str, 
                          amounts: list[int]) -> dict:
    """
    Find the best route for different trade sizes.
    Larger trades may need different routes due to liquidity depth.
    
    Returns:
        {amount: best_route} mapping
    """
    results = {}
    for amount in amounts:
        quote = await get_quote(input_mint, output_mint, amount)
        out_amount = int(quote.get("outAmount", 0))
        price_impact = float(quote.get("priceImpactPct", 0))
        routes = quote.get("routePlan", [])
        
        results[amount] = {
            "out_amount": out_amount,
            "price_impact": price_impact,
            "num_routes": len(routes),
            "route_summary": [
                {"dex": r["swapInfo"]["ammKey"] if "swapInfo" in r else "unknown",
                 "pct": r.get("percent", 0)} 
                for r in routes[:3]
            ]
        }
    return results
```

## Best Practices

1. **Always validate quotes** before executing — don't swap blind even on your own quote
2. **Set min_output_amount** — reject quotes below your minimum to prevent sandwich attacks
3. **Use dynamicComputeUnitLimit** — Jupiter will estimate the right CU budget
4. **Prefer USDC as intermediate** — most pairs have deeper USDC pools
5. **Check `routePlan`** — ensure trades aren't routing through unknown AMMs

## Common Token Addresses (Mainnet)

| Token | Mint Address |
|-------|-------------|
| SOL | `So11111111111111111111111111111111111111112` |
| USDC | `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v` |
| USDT | `Es9vMFrzaCERmJfrF4H2FYD4KCoNkY11McCe8BenwNYB` |
| JUP | `JUPyiwrYJFskUPiHa7hkeR8VUtAeFoSYbKedZNsDvCN` |
| RAY | `4k3Dyjzvzp8eMZWUXbBCjEvwSkkk59S5iCNLY3QrkX6R` |
| ORCA | `orcaEKTdK7LKz57vaAYr9QeNsVEPfiu6QeMU1kektZE` |
