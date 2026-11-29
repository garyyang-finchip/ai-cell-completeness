# Ethereum Magicians reply: revision 0.1.2

A reply in the discussion topic, posted together with the renaming of the topic to "ERC-8523: AI Cell Completeness Framework (ACCF)". It carries the evidence note of the Sepolia run of this revision under "Evidence on Sepolia"; later corrections to that note are made by editing this post, not by a second reply.

Body, everything below the line:

---

## Revision 0.1.2: ERC-8523

The editors assigned the number 8523. The specification is now `ERCS/erc-8523.md` with its assets in `assets/erc-8523/`, and this topic carries the number in its title. The model of 0.1.1 is unchanged. Three implementation issues are fixed, and the two open questions of the last round are answered.

**Fixes**

1. **The authorization expiry follows the grants in force.** In 0.1.1 the expiry was a running minimum over every grant made under a control version, so a renewal or a revocation could not move it: a unit assessed again after renewing a grant still lapsed at the old expiry. The expiry is now the earliest expiry among the grants in force, recomputed at every grant, renewal and revocation. A renewal or a revocation removes the expiry it replaces and keeps the earlier expiry of any other grant in force; a grant whose expiry has already passed is refused. The reference implementation bounds a unit at sixteen grants in force.
2. **The lapse check uses the closure.** A statement that reaches the authorization configuration only through a declared relation, for example a statement on the execution supply where the execution entry declares that it relies on the authorization configuration, now lapses with the grant, like every other dependency check.
3. **A snapshot decides only what rests on it.** In 0.1.1 one snapshot anywhere among the statements consulted kept a unit from being cell-complete, even a snapshot the policy's conflict rule passed over. A unit is now cell-complete when the overall result is satisfied both with every snapshot at its reported result and with every snapshot counted as undetermined. A snapshot that is the only support of a requirement still leaves the unit not current, and `EVIDENCE_UNVERIFIED` still reports every snapshot consulted.

**Open questions of the last round**

- **Class 22 and the authorization configuration: yes.** The resources that can meet an obligation are those the parties authorized to dispose of them can use. Class 22 now depends on the authorization configuration, so eight classes do: 6, 12, 16, 17, 18, 19, 22 and 23. The Baseline stays at version 1.
- **Dependencies a profile requires: yes, met directly or through the closure.** A profile can lengthen a requirement's mask with the existing `Requirement.dependencies`. Issuance checks the closure of the statement's mask against it, so a requirement that names an entry is met by a statement that names it, or by one whose entries declare that they rely on it.

Things that must not happen 17 to 20 cover the three fixes, each with a test that fails on 0.1.1 and passes on 0.1.2.

**Numbers**

132 tests. The unit registry is 24,373 bytes and links two libraries. The pull request is [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237); the reference repository is [garyyang-finchip/ai-cell-completeness](https://github.com/garyyang-finchip/ai-cell-completeness), with the changes in its CHANGELOG and the review record in `docs/decision-log.md`.

**Evidence on Sepolia**

The three worked cases ran on Sepolia with the code of this revision, on new contracts: 58 transactions, all successful. Unit registry `0xE60891306B6a2f72F2744cC15d7EDB694AAbdF54`, statement registry `0xc8e307353F65Bd3dC06B52786Ae65627993aC050`, profile registry `0x9b5df56D83687fe14FFC21c2b2D8C54F7a87BF46`, grant library `0x4192b1e3Db8693942A66A018896c3D72f8648321`. The reference registries of ERC-8419, ERC-8468 and ERC-8490 and the records the 0.1.1 run left in them were reused. At the end the upgraded unit, the successor and the group are cell-complete under the run's policy and the retired child is not, read back directly from the chain. The contracts of 0.1.1 stay on chain as history. Transactions and the state read back: `docs/sepolia-evidence.md` in the reference repository; the 0.1.1 run is in `docs/sepolia-evidence-0.1.1.md`.

Open questions for this round:

- Should the bound on grants in force be fixed by the specification, so that every implementation recomputes the expiry at the same cost, or stay an implementation choice?
- Should a policy be able to refuse snapshots outright, so that a consumer that wants every dynamic reference read gets an undetermined result instead of a labelled snapshot?
