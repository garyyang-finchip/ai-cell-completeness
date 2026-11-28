# Ethereum Magicians reply: revision 0.1.1

A reply in the discussion topic. It carries the evidence note of the Sepolia run of this revision under "Evidence on Sepolia"; later corrections to that note are made by editing this post, not by a second reply.

Body, everything below the line:

---

## Revision 0.1.1

Review revision of the first package. The framework is unchanged: three axes joined by "and", twenty-seven Baseline classes, five objects, a state that is derived and never stored. Four implementation issues are fixed, and the defaults the first package chose are settled.

**Fixes**

1. **Issuance binds the assessed state.** A statement carries the dependency digest its assessor assessed. The registry refuses it when the unit's current digest for the statement's dependencies differs, so a transition mined between reading and issuing cannot leave a statement recorded against a state nobody looked at. Changes outside the statement's dependencies do not block it.
2. **A transition needs the scope of every change it makes.** Manifest scope for entries and relations, state scope for the operating state, boundary scope for a new descriptor. An operator holding the state scope cannot change an entry by calling it a suspension. Retirement and extension kinds stay with the controller.
3. **Membership declarations are kept.** A member's declaration that a membership affects it is stored with the membership. Ending the membership by either side applies it; the member can change it, which reopens its conclusions.
4. **Authorization is versioned apart from control.** Operators, account approvals, the recovery rule and the derivation allowance form the authorization configuration, with its own revision and dependency bit. Grant expiry is checked by time. An unused account approval lapses with a control change.

**Rulings on the defaults**

- Every manifest entry has a revision. A rollback is a new state and revives no conclusion; an assessor can reconfirm evidence that does not depend on time.
- Entries can declare what they rely on; a statement depends on the closure. Every Baseline class depends on the boundary, and seven classes on the authorization configuration. In the upgrade case, a lineage scheme that declares it relies on the model makes eight requirements reopen, not five: the count is a result of the case, not a rule.
- Evidence references are dynamic or static. A policy that does not read dynamic references gets a labelled snapshot, never the state.
- Adapter calls are isolated: fixed gas allowance, fixed-size answer, range checks. An evaluation without enough gas for an allowance reverts, so a result never depends on the caller's gas.
- The evaluation reports a receipt over the policy, the unit's versions, the statements consulted and the results.
- Acyclic membership is the invariant; the reference implementation's rank is one way to keep it.
- Limits on derivation are dimensions chosen in proportion to profile, duties and consequences; the intervention path has to be one that can be carried out and is accountable, without fixing who holds it; human approval is one mechanism a high-consequence profile may require.

**Numbers**

126 tests. `discussions-to` points at this topic. The pull request is [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237); the reference repository is [garyyang-finchip/ai-cell-completeness](https://github.com/garyyang-finchip/ai-cell-completeness), with the changes in its CHANGELOG and the rulings in `docs/decision-log.md`.

**Evidence on Sepolia**

The three worked cases ran on Sepolia with the code of this revision: 70 transactions, all successful. Unit registry `0xC8Db64b999A4577Cbaf62CaD314f12da63456ee4`, statement registry `0xE16e7054Dcd4914e9675e79f26A1252FEA64Bdb4`, profile registry `0xdB21d8B442b7B08655B16212C6A2b11b1d159960`. At the end the upgraded unit, the successor and the group are cell-complete under the run's policy and the retired child is not, read back directly from the chain. On the way, a suspension of a safety binding with no manifest change opened exactly the two requirements that rest on it; a model upgrade reopened the eight requirements whose dependencies reach the model; an operator grant made the second member's acceptance refused until it was assessed with the grant; and a group's removal of a member applied the declaration that member made when it joined. Transactions and the state read back: `docs/sepolia-evidence.md` in the reference repository.

Open questions for this round:

- Are the seven classes that depend on the authorization configuration the right set, or should class 22 (ability to meet obligations) join them where payments run through delegated accounts?
- Should a profile be able to require that a scheme declares relations to particular entries, so that the relation is checked rather than left to the unit?
