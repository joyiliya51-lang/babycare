
BabyCare is a simple two-contract Clarity project that issues and tracks tokenized prenatal care vouchers for expecting mothers, and maintains a registry of verified mothers and clinics. There are no cross-contract calls or trait usage; each contract is self-contained.

## Contracts

- babycare-voucher.clar
  - A minimal fungible-like voucher implementation managed within the contract (no SIP-010 trait usage).
  - Features:
    - Admin initialization and rotation
    - Whitelisting of mothers eligible to receive vouchers
    - Mint vouchers to whitelisted mothers
    - Transfer and redeem (burn) vouchers
    - Pause/unpause transfers/redemptions
    - Read-only queries: balance, total-supply, paused, is-mother

- babycare-registry.clar
  - A simple registry for mothers and clinics, plus appointment scheduling and lifecycle management.
  - Features:
    - Admin initialization and rotation
    - Register mothers (self-registration) and verify (admin)
    - Register clinics (admin) and activate/deactivate
    - Schedule, approve, complete, or cancel appointments
    - Read-only queries for mothers, clinics, and appointments

## Design Notes

- No cross-contract calls or trait usage.
- Vouchers are tracked via explicit balances and total-supply data vars and maps.
- All state mutations return a Clarity response type, with error codes for deterministic control flow.
- Names are stored as `string-ascii`; notes are optional short strings.
- Timestamps use `block-height` for simplicity.

## Project Structure

```
/ babycare
  / contracts
    babycare-voucher.clar
    babycare-registry.clar
  Clarinet.toml
  package.json
  README.md
```

## Getting Started

1. Initialize admin in each contract (once):
   - Call `init-admin` from the desired admin principal.
2. Use `babycare-registry.clar` to:
   - `register-mother` (self), then admin `verify-mother`.
   - Admin `register-clinic`, optionally `deactivate-clinic` / `activate-clinic`.
   - Mothers can `schedule-appointment`; clinics can `approve-appointment` and `complete-appointment`.
3. Use `babycare-voucher.clar` to:
   - Admin `add-mother` and `mint-to` to distribute vouchers.
   - Mothers can `transfer` or `redeem` vouchers.

## Development

- Create contract scaffolds:
  - `clarinet contract new babycare-voucher`
  - `clarinet contract new babycare-registry`
- Check contracts: `clarinet check`
- Tests can be added under `tests/` using Clarinet’s test runner.

## Security Considerations

- Admin functions are restricted; set admin carefully and rotate if needed.
- `pause` stops transfers and redemptions in `babycare-voucher` to handle emergencies.
- Registry verification is an admin-controlled process; ensure proper operational controls off-chain.
