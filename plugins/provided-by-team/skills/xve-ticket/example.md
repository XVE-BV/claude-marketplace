# Example ticket (tone and length)

The target: short, scannable, every line useful. Invented example.

```
TITLE: [Exact sync] No sales order in Exact for ~30 bunkerings
TYPE: Bug    PRIORITY: High    ESTIMATE: 2h 15m

PROBLEM
Bunkerings without a delivery address get no sales order in Exact, so they are never invoiced.
About 30 since 3 November, still happening every day.
Sentry: https://xve.sentry.io/issues/123456/

CAUSE
SalesOrderService returns an empty order when the delivery address is null, and Exact rejects
it (SalesOrderService.php:684).

DONE WHEN
1. When a bunkering has no delivery address, then its sales order in Exact uses the customer's main address.
2. When a bunkering has a delivery address, then the sales order works as before.
3. When the repair command has run, then the ~30 bunkerings since 3 November have a sales order in Exact.

SCOPE
Out: making the delivery address required in the form (separate Story).

WATCH OUT
- A second run of the repair command must not create duplicates in Exact.

CODE (@ a1b2c3d)
- Builds the lines: SalesOrderService.php:684
- Sync job: SyncSalesOrderJob.php:41
- Related: GDW-1612 (same sync, VAT code mapping)

ORIGINAL REQUEST
"Sinds vorige week zien we een aantal bunkeringen niet meer in Exact. Kunnen jullie kijken?"
```

```
Opbouw: investigation 0 + fix 45m + data repair 30m + tests 30m = 1h 45m, +25% (Exact) = 2h 11m → 2h 15m
```

Not split: the repair command needs the new address fallback, so it cannot be merged alone.
