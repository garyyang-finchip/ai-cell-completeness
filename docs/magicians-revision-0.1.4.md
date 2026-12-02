# Ethereum Magicians reply: revision 0.1.4

A reply to post 7 of the discussion topic (use Reply on that post). It carries the revised text and the tests announced in the first reply to post 7. The evidence note of the Sepolia run of this revision goes under "Evidence on Sepolia" by editing this post, not in a second reply. The pull request is updated after this post.

Body, everything below the line:

---

## Revision 0.1.4: window limits

Post 7 is right: `maxAge` runs from `issuedAt`, and issuance accepts any observation window that has ended, so a statement issued today about a quarter that ended six months ago passes a 30-day `maxAge`. 0.1.4 adds a bound that runs from the end of the window, set per requirement.

**Revised text**

Section 9.1, the list of what a policy states, gains:

> for requirements it chooses, a maximum age of the observation window, if it wants one (**window limits**);

and after the list:

> The age of a statement runs from its issuance; the age of what it reports runs from the end of its observation window. Issuance accepts any window that has ended, so a statement made today about a period that ended long ago is new and reports old facts. A window limit names requirements of the profile and a duration. For those requirements, a statement whose observation window ended longer ago than that does not count; for the other requirements it covers, it still counts. Where several window limits name a requirement, the smallest applies. An implementation MAY bound the number of window limits.

Section 9.2, step 1: an assessor's statement does not count for a requirement when its observation window ended longer ago than the policy's window limit for the requirement; the result for that requirement is undetermined and the reason is flagged. Section 9.4: `STALE` now reads "A statement expired or is older than the policy accepts, or its observation window ended longer ago than the policy accepts for a requirement". One thing that must not happen is added:

> 23. A statement counts for a requirement although its observation window ended longer ago than the policy accepts for that requirement.

The Rationale gains "Window limits per requirement", Security Considerations a sentence on when to set them, and section 5.5 refers to section 9.1 for how recent the window of Class 21 has to be.

**Implementation**

- `PolicyInput` and `Policy` gain `windowLimits`, a list of `WindowLimit { uint256 requirements; uint48 maxAge; }`, with the requirements as a bitmap of the profile's indices. `registerPolicy` refuses a limit that names no requirement, names one the profile does not have, or has no bound, and more than eight limits.
- `evaluate` takes, for each requirement, the smallest limit that names it and flags `STALE` when `observedTo + limit < timepoint`. `applicability` is unchanged: the limit belongs to the policy, not to the statement.
- The policy document schema gains `windowLimits`. The example policy and the policy of the worked cases limit the window of Class 21 to 90 days.
- `registerPolicy` takes the new struct, so the ERC-165 identifier of `IACCFStatements` changes to `0x28e2abe3`. The unit registry and the libraries are unchanged.

**Tests**

137 tests, all passing. Three are new:

- `test_23_a_window_older_than_the_policy_accepts_does_not_count_for_that_requirement`: a statement issued today about a window that ended 180 days ago passes a 30-day `maxAge`. Under a 90-day limit on Class 21 it does not count for Class 21 and still counts for the other economic requirements it covers. A statement about a window that ended 89 days ago counts for one more day and then stops.
- `test_policy_can_limit_the_age_of_observation_windows_per_requirement`: a limit on the economic axis and two naming Class 21; the smallest applies, and the same statements still apply under a policy without limits.
- `test_policy_refuses_malformed_window_limits`.

**Evidence on Sepolia**

The three worked cases ran on Sepolia with the code of this revision, on new contracts: 57 transactions, all successful. Unit registry `0x08dA6357A602EB3eBAf4426d6F5C2b28995dE432`, statement registry `0xD75355B2b637287f8EdeDe2c82d282B12c7fd2e2`, profile registry `0x1564bCB0A94D176560A538B5dFE0b9e4c89ED827`; the manifest and grant libraries and the reference registries of ERC-8419, ERC-8468 and ERC-8490 were reused. The policy of the run limits the observation window of Class 21 to 90 days, as `policyOf` reads it back, and the statement registry reports the new `IACCFStatements` identifier `0x28e2abe3` through ERC-165. At the end the upgraded unit, the successor and the group are cell-complete under that policy and the retired child is not, read back directly from the chain. The contracts of earlier revisions stay on chain as history. Transactions and the state read back: `docs/sepolia-evidence.md` in the reference repository.

The pull request [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237) carries this text from this revision on; the reference repository is [garyyang-finchip/ai-cell-completeness](https://github.com/garyyang-finchip/ai-cell-completeness).
