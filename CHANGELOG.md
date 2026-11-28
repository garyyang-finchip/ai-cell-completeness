# Changelog

## 0.1.0 (2026-11-28)

First package.

- Specification `ERCS/erc-9999.md` (placeholder number), requiring ERC-165 and ERC-6372.
- Reference implementation: `ACCFUnitRegistry`, `ACCFProfileRegistry` with the Baseline class table (version 1, twenty-seven classes), `ACCFStatementRegistry` with evaluation policies and the derived view; adapters for ERC-8419, ERC-8468 and ERC-8490; an example consumer, `ACCFInteractionGate`.
- 113 Foundry tests in seven suites: the three worked cases, the ten things that must not happen, the adapters against the reference registries of the three ERCs, and vectors replayed from a second implementation.
- JSON Schemas for the six documents, twenty-two example documents, six vector files, and an informative mapping of twelve published ERCs.
- `tools/accf.mjs`: commitments, schema checks, the economic rules of section 5.5 and vector generation.
- Evidence run in eight phases, rehearsed on a local chain (65 transactions).
- Filing package for `ethereum/ERCs` (50 files), discussion post draft, filing and Sepolia runbooks.
