Discount Registry (Clarity v2)

Overview
Adds an independent discount-registry contract enabling riders to self-manage fare discounts (basis points 0–10000). No cross-contract calls or traits.

Technical Implementation
- New contract: contracts/discount-registry.clar
- Storage: (define-map discounts principal uint)
- Errors: err-bps-range (u100), err-already-exists (u409), err-not-found (u404)
- Public fns: register-discount, update-discount, unregister-discount
- Read-only fns: get-discount, has-discount
- Clarity v2 compliant with comprehensive error handling

Testing & Validation
- ? clarinet check passes locally
- ? npm test passes (vitest)
- ? CI workflow added for syntax check via Hiro Systems Clarinet Docker image
- ? Line endings normalized (CRLF ? LF) for modified files
