# Ethereum Magicians reply: revision 0.1.3

A reply to post 4 of the discussion topic (use Reply on that post). It carries the revised text and the tests promised in post 5, and the evidence note of the Sepolia run of this revision under "Evidence on Sepolia"; later corrections to that note are made by editing this post, not by a second reply. The pull request is updated after this post.

Body, everything below the line:

---

## Revision 0.1.3: grants that expire without being revoked

The trace in post 4 is right. In 0.1.2 an expired grant stayed among the holders, so `authorizationExpiry` stayed at its expiry, and `_classify` compared that value with the time of the evaluation rather than with the statement's issuance. Every statement whose closure reached the authorization configuration lapsed, including statements made after the grant expired, until the controller revoked it; and sixteen expired grants blocked a new operator with `TooManyOperators`. The rule proposed in post 4 is adopted as written:

> A statement lapses only when a grant in force at its issuance has expired since.

The existing tests were checked against it, and no case was found where a statement relies on a grant that had already expired when it was issued. Such a grant was not in force when the assessor assessed the unit. And while a statement applies, the authorization revision is unchanged, so the grants it was issued against are the ones still on record.

**Revised text**

Section 7.2, the sentences after "advances the authorization revision":

> A grant is in force until the end of its expiry unless it was revoked or replaced or the control relation changed. The **authorization expiry** is the earliest expiry among the grants in force when it is read: a renewal or a revocation removes the expiry of the grant it replaces or ends, a grant that expires stops counting without any transaction, and the earlier expiry of any other grant in force is kept. With no grant in force there is no authorization expiry. A grant whose expiry has already passed cannot be made, and grants that have expired leave the grants in force at the next change of the authorization configuration, so that they hold no place. A statement whose dependencies include the authorization configuration records the authorization expiry at its issuance. It stops applying when the revision advances, and when the expiry it recorded passes: a grant in force at its issuance has expired since, so the authorization it was assessed with no longer holds in full. A grant that had expired before the statement was issued was not part of that authorization and does not affect it. An implementation MAY bound the number of grants in force.

Section 8.3, condition 4 for a statement to support a current judgment:

> if its dependencies include the authorization configuration, directly or through the closure of its mask, the authorization expiry it recorded at issuance, if any, has not passed: no grant in force at its issuance has expired since;

Section 8.1 adds the authorization expiry at issuance to what the registry records for such a statement, and section 9.4 now reads: `AUTHORIZATION_LAPSED`: a statement depends on the authorization configuration, directly or through the closure of its mask, and a grant in force at its issuance has expired since. Two things that must not happen are added:

> 21. A statement lapses because of a grant that had expired before it was issued.
> 22. Grants that have expired keep a new grant from being made.

**Implementation**

- `ACCFGrantLib.set` first removes the grants that have expired, from `holders` and from the records, then sets the grant and recomputes the earliest expiry.
- `unitOf` returns the earliest expiry among the grants in force when it is read.
- `issue` records `authorizationExpiry` on the statement when the closure of its mask includes the authorization configuration. `_classify` compares that recorded value with the timepoint, so it no longer reads the unit's expiry, or the closure, at evaluation time.
- `Statement` gains the field `authorizationExpiry`. No function signature changes, so the interface identifiers are unchanged. The unit registry is 24,439 bytes.

**Tests**

134 tests, all passing. Two are new, and both fail on 0.1.2:

- `test_21_an_expired_grant_reaches_only_the_statements_issued_while_it_was_in_force`: two grants are made, and the shorter one expires without being revoked. The statements assessed while it was in force lapse. The unit is then assessed again with no transaction in between, and it is cell-complete. Those new statements lapse at the expiry of the longer grant, which was in force at their issuance. Once no grant is in force, a new assessment stands.
- `test_22_expired_grants_leave_the_grants_in_force_at_the_next_change`: sixteen grants expire, a seventeenth operator is granted, and the expired records are gone.

On the bound asked about in the 0.1.2 post: now that expired grants leave at the next change, the bound limits only grants actually in force. It stays an implementation choice; the reference implementation allows sixteen.

**Evidence on Sepolia**

The three worked cases ran on Sepolia with the code of this revision, on new contracts: 58 transactions, all successful. Unit registry `0xBDdA2eeb6759F476844C681218138b8e9AbeDC64`, statement registry `0xf956ae3E42BA243d643ab390163a8d20B1591f52`, profile registry `0xD61ee87695CBCFf7a3B450Ab57a0f89b44c802aF`, grant library `0x039A551961e0304c431bc254aa16Fba712E45D45`. The reference registries of ERC-8419, ERC-8468 and ERC-8490 and the records in them were reused. At the end the upgraded unit, the successor and the group are cell-complete under the run's policy and the retired child is not, read back directly from the chain. The contracts of 0.1.2 and 0.1.1 stay on chain as history. Transactions and the state read back: `docs/sepolia-evidence.md` in the reference repository.

The pull request [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237) carries this text from this revision on; the reference repository is [garyyang-finchip/ai-cell-completeness](https://github.com/garyyang-finchip/ai-cell-completeness).
