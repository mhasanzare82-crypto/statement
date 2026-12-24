# Statement

Local-first LBank trading statement and analytics application.

## Architecture baseline

- Flutter Web presentation with a dark trading-terminal theme.
- Responsive navigation shell for desktop and mobile layouts.
- Domain models and repository contracts separated from storage details.
- Local database contract defined for the future IndexedDB adapter.
- Typed application failures and result handling.
- No remote backend is required by the approved first-version architecture.

## Development principles

1. Preserve imported source records as immutable raw data.
2. Keep trade-cycle reconstruction separate from execution records.
3. Keep trade analytics separate from whole-account analytics.
4. Version formulas and retain calculation provenance.
5. Never execute arbitrary user-supplied code in the custom formula engine.
6. Add automated tests alongside each functional module.

## Current stage

Stage 2 establishes the app shell, theme, domain foundations, repository
contracts, and local-database abstraction. Import, persistence, trade
reconstruction, and analytics follow in later stages.
