# Ethereum Magicians reply: revision 0.1.5

A reply to post 12 of the discussion topic (use Reply on that post). It answers the question of post 12 with the revised text, the tests and the evidence of the Sepolia run of this revision, so no separate announcement precedes it. The pull request is updated after this post.

Body, everything below the line:

---

## Revision 0.1.5: minimum window duration

A window limit of 0.1.4 bounds how long ago the observation window ended, not how long it lasted, so a statement about one profitable hour that ended yesterday passes it. Both ends of the window are on the record (`observedFrom`, `observedTo`), so 0.1.5 adds a minimum duration next to the age bound.

**Revised text**

Section 9.1, the list of what a policy states:

> for requirements it chooses, a maximum age of the observation window, a minimum duration of it, or both, if it wants them (**window limits**);

and after the list:

> A window limit names requirements of the profile and a maximum age of the window, counted from its end, a minimum duration of the window, or both. For those requirements, a statement whose observation window ended longer ago than the maximum age, or lasted less than the minimum duration, does not count; for the other requirements it covers, it still counts. Where several window limits name a requirement, the smallest maximum age and the largest minimum duration apply. Together the two bounds keep the window recent and long enough that a favourable short period cannot stand for the whole; whether the window covers whole accounting periods is a matter of the method (class 20), which a policy can restrict. An implementation MAY bound the number of window limits.

Section 9.2, step 1: an assessor's statement does not count for a requirement when its observation window does not meet the policy's window limit for the requirement. Section 9.4 adds a flag, and `STALE` goes back to the age of the statement only:

> `WINDOW`: A statement's observation window ended longer ago, or lasted less, than the policy's window limit for a requirement accepts

Thing that must not happen 23 now reads:

> 23. A statement counts for a requirement although its observation window ended longer ago, or lasted less, than the policy accepts for that requirement.

The Rationale ("Window limits per requirement") gives the reason for the duration, Security Considerations say when to set it, and section 5.5 refers to section 9.1 for how long the window of Class 21 has to last.

**Sustained surplus or a chosen window**

With both bounds there is little left to choose. With the end within 30 days and a duration of at least 90 days, the window has to cover most of the last quarter, whatever the assessor would rather show; a duration of a year takes seasonal income in, which question 6 of the first post asked about. What a duration cannot catch is a window put together from favourable pieces, or income booked into the window from outside it. That is a matter of method: Class 20 requires the accounting boundary, the measurement method and the window to be stated and checkable, and a policy can accept only methods that fix the window to whole accounting periods.

**Implementation**

- `WindowLimit` becomes `{ uint256 requirements; uint48 maxAge; uint48 minDuration; }`. `registerPolicy` refuses a limit with neither bound, as well as a limit that names no requirement or one the profile does not have, and more than eight limits.
- `evaluate` takes, for each requirement, the smallest maximum age and the largest minimum duration among the limits that name it, and flags `WINDOW` when `observedTo + maxAge < timepoint` or `observedTo - observedFrom < minDuration`. `applicability` is unchanged: the limit belongs to the policy, not to the statement.
- The policy document schema takes `maxAge`, `minDuration` or both in each entry of `windowLimits`. A second example policy, `policy-sustained.json`, limits the window of Class 21 to one that ended within 30 days and lasted at least 90 days.
- `registerPolicy` takes the new struct, so the ERC-165 identifier of `IACCFStatements` changes to `0x2702b483`. The unit registry and the libraries are unchanged.

**Tests**

138 tests, all passing.

- `test_23_a_window_outside_the_policy_limit_does_not_count_for_that_requirement`: the cases of 0.1.4, now flagged `WINDOW`, and a policy with a 30-day maximum age and a 90-day minimum duration on Class 21. A statement about the last hour does not count for Class 21 and still counts under a policy without limits; a statement about 90 days that ended now does.
- `test_policy_takes_the_largest_minimum_duration_of_the_limits_naming_a_requirement` (new): a week on the economic axis and 30 days on Class 23; a window of 10 days leaves Class 23 open only. A limit with a duration and no maximum age accepts a long window that ended 300 days ago.
- `test_policy_can_limit_the_age_of_observation_windows_per_requirement` and `test_policy_refuses_malformed_window_limits`, adjusted.

**Evidence on Sepolia**

The three worked cases ran on Sepolia with the code of this revision, on new contracts: 58 transactions, all successful. Unit registry `0x1E917f362B1b506A68BB736e852CBfF6f3130Bd1`, statement registry `0x7d0D321D1c44584bd03dB50040075b76312554F9`, profile registry `0x01803BF447B2F14D4628c3d5075390169FA35bEd`; the manifest and grant libraries and the reference registries of ERC-8419, ERC-8468 and ERC-8490 were reused. The run registers two policies: the policy of the run, with the 90-day maximum age on Class 21, and the sustained policy of the example, 30 days and 90 days. The statements of the run observe windows that began when each unit was registered, minutes before. Read back directly from the chain: under the policy of the run the upgraded unit, the successor and the group are cell-complete and the retired child is not; under the sustained policy none is, and `evaluate` for the successor returns `WINDOW` with Class 21 the only open requirement. `policyOf` returns the window limit of 30 days and 90 days, and the statement registry reports the identifier `0x2702b483` through ERC-165. The contracts of 0.1.4 and earlier stay on chain, untouched. Transactions and the state read back: `docs/sepolia-evidence.md` in the reference repository.

The pull request [ethereum/ERCs#2237](https://github.com/ethereum/ERCs/pull/2237) carries this text from this revision on; the reference repository is [garyyang-finchip/ai-cell-completeness](https://github.com/garyyang-finchip/ai-cell-completeness).
