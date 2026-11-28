# Vendored reference implementations

The adapter tests and the evidence run read records of three other ERCs through the reference registries of those ERCs. The files in this directory are those reference implementations, copied unchanged from the `assets` directory of `ethereum/ERCs` at commit `f41b964` (2026-11-28):

| Directory | Source | Used for |
| --- | --- | --- |
| `erc-8419/` | `assets/erc-8419/contracts/` (scheme registry, assertion registry, interfaces) | `ACCFAdapter8419` |
| `erc-8468/` | `assets/erc-8468/contracts/` (specification registry, binding registry, libraries) | `ACCFAdapter8468` |
| `erc-8490/` | `assets/erc-8490/contracts/` (meditation registry, interfaces) | `ACCFAdapter8490` |

They are test and demonstration material. They are not part of the ACCF specification and are not filed with it. Their licence is CC0-1.0, as stated in each file.
