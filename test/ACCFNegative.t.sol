// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-8523/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-8523/contracts/ACCFErrors.sol";

contract SupportingAdapter {
    bool internal _supported = true;

    function withdraw() external {
        _supported = false;
    }

    function probe(address, bytes32, address, bytes32, bytes32) external view returns (uint256, uint256) {
        return (_supported ? 1 : 2, 0);
    }
}

/// @notice The things that must not happen, one test per group. Other suites repeat several of them in
///         more detail; this one is the list a reader can check against the specification.
contract ACCFNegativeTest is ACCFBase {
    bytes32 internal unit;

    function setUp() public override {
        super.setUp();
        unit = _register(controller, "alpha");
    }

    /// 1. Evidence that expired, was revoked, or comes from a source the consumer does not accept.
    function test_1_expired_revoked_or_unaccepted_evidence_does_not_support() public {
        // a source the consumer did not accept
        _assessAll(stranger, unit);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.open, INFRA | PROTO | ECON);

        // revoked
        _assessAll(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        bytes32 id = statements.latestOf(unit, profileId, assessor, 10);
        vm.prank(assessor);
        statements.revoke(id, keccak256("withdrawn"));
        assertFalse(_eval(unit).cellComplete);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        assertTrue(_eval(unit).cellComplete);

        // expired
        vm.warp(T0 + 91 * DAY);
        e = _eval(unit);
        assertFalse(e.cellComplete);
        _assertResult(e.overall, T.Result.Undetermined);
    }

    /// 2. Three axes taken from different subjects or from incompatible versions.
    function test_2_axes_from_other_subjects_or_versions_do_not_combine() public {
        bytes32 other = _register(controller, "beta");
        // two axes stated about this unit, the third about another unit of the same controller
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(assessor, other, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.axes[2], T.Result.Undetermined);
        assertFalse(e.cellComplete);

        // the economic axis is then assessed on a later configuration than the other two rest on
        _upgrade(controller, unit, "alpha", T.SEC_CAPABILITY, 2);
        _issue(assessor, unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        e = _eval(unit);
        _assertResult(e.axes[0], T.Result.Undetermined);
        _assertResult(e.axes[1], T.Result.Undetermined);
        _assertResult(e.axes[2], T.Result.Satisfied);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_INAPPLICABLE);

        // a statement of one unit cannot be linked as the earlier statement of another
        bytes32 foreign = statements.latestOf(other, profileId, assessor, 19);
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.supersedes = foreign;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidSupersedes.selector, foreign));
        vm.prank(assessor);
        statements.issue(s);
    }

    /// 3. Accepted conclusions that contradict each other. (Adapter errors: ACCFAdapters.t.sol.)
    function test_3_contradicting_accepted_conclusions_are_not_a_pass() public {
        _assessAll(assessor, unit);
        _issue(assessor2, unit, T.AXIS_PROTOCOL, PROTO, T.Result.NotSatisfied);
        bytes32 both = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_REQUIREMENT, T.CONFLICT_UNDETERMINED);
        T.Evaluation memory e = statements.evaluate(unit, both);
        _assertResult(e.axes[1], T.Result.Undetermined);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_CONFLICT);
    }

    /// 4. A child that cites its parent's record or holds the parent's balance a second time.
    function test_4_child_takes_nothing_it_was_not_granted() public {
        vm.prank(controller);
        units.claimAccount(unit);
        _assessAll(assessor, unit);
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, T.LIMIT_BUDGET, 0, 0, 100));
        vm.warp(T0 + DAY);
        vm.prank(controller);
        (bytes32 child,) = units.derive(unit, _unitInput("child"), T.DerivationTerms(100, new bytes32[](0)));

        // no conclusion came with the derivation
        assertEq(_eval(child).open, INFRA | PROTO | ECON);
        // the parent's earning period is not the child's
        T.StatementInput memory s = _statement(child, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.observedFrom = T0 - 30 * DAY;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.WindowPrecedesUnit.selector, T0 - 30 * DAY, T0 + DAY));
        vm.prank(assessor);
        statements.issue(s);
        // the parent's account is inside the parent's boundary only
        bytes32 key = units.accountKey(controller);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyClaimed.selector, key, unit));
        vm.prank(controller);
        units.claimAccount(child);
        // the whole budget was granted once; a second child gets none of it
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, unit, T.LIMIT_BUDGET));
        vm.prank(controller);
        units.derive(unit, _unitInput("child-2"), T.DerivationTerms(1, new bytes32[](0)));
        // and the child cannot pass on more than it received
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AllowanceWidened.selector, T.LIMIT_BUDGET));
        vm.prank(controller);
        units.setDerivationAllowance(child, T.DerivationAllowance(true, T.LIMIT_BUDGET, 0, 0, 101));
    }

    /// 5. An old conclusion used after an upgrade that affects it.
    function test_5_old_conclusion_does_not_survive_an_upgrade_it_depends_on() public {
        _assessAll(assessor, unit);
        bytes32 economic = statements.latestOf(unit, profileId, assessor, 20);
        // the upgrade changes cost (execution resources) and authority (control section)
        _upgrade(controller, unit, "alpha", T.SEC_EXECUTION, 2);
        _upgrade(controller, unit, "alpha", T.SEC_CONTROL, 2);
        (bool applicable, uint32 flags) = statements.applicability(economic, false);
        assertFalse(applicable);
        assertEq(flags, T.FLAG_INAPPLICABLE);
        assertFalse(_eval(unit).cellComplete);
        // the record itself still says what it said, for the configuration it was issued on
        T.Statement memory s = statements.statementOf(economic);
        _assertResult(s.result, T.Result.Satisfied);
        assertEq(s.manifestVersion, 1);
        assertEq(units.unitOf(unit).manifestVersion, 3);
    }

    /// 6. A group that counts a member's resource as its own. (Arithmetic of group accounts: the vectors.)
    function test_6_group_does_not_hold_what_a_member_holds() public {
        bytes32 group = _registerRanked(controller, "group", 1);
        bytes32 capacity = keccak256("shared capacity entitlement");
        vm.prank(controller);
        units.claimResource(unit, capacity);
        vm.prank(controller);
        bytes32 proposal = units.proposeMembership(group, unit, true, false, keccak256("terms"), "", T0 + DAY);
        vm.prank(controller);
        units.acceptMembership(proposal, true);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyClaimed.selector, capacity, unit));
        vm.prank(controller);
        units.claimResource(group, capacity);
        // membership does not make the member's conclusions the group's
        _assessAll(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        assertEq(_eval(group).open, INFRA | PROTO | ECON);
    }

    /// 7. Interaction under a shared rule set without authorization: ACCFCases.t.sol,
    ///    test_caseC_interaction_with_refusal. Here: an authorization is not implied by anything else.
    function test_7_no_record_grants_authority_to_act() public {
        _assessAll(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        // the assessor that found the unit complete, and an account inside its boundary, hold no authority
        address agent = makeAddr("agent");
        vm.prank(controller);
        units.approveAccount(unit, agent, true);
        vm.prank(agent);
        units.claimAccount(unit);
        assertFalse(units.isAuthorized(unit, assessor, T.SCOPE_MANIFEST));
        assertFalse(units.isAuthorized(unit, agent, T.SCOPE_MANIFEST));
        assertFalse(units.isAuthorized(unit, agent, T.FIRST_APPLICATION_SCOPE));
        T.TransitionInput memory input = _transitionInput(T.KIND_REPAIR);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, agent));
        vm.prank(agent);
        units.transition(unit, input);
    }

    /// 8. Baseline conditions answered "not applicable".
    function test_8_baseline_conditions_cannot_be_declared_not_applicable() public {
        for (uint8 i = 0; i < 27; ++i) {
            (uint8 axis,) = profiles.baselineClass(i + 1);
            T.StatementInput memory s = _statement(unit, axis, uint256(1) << i, T.Result.NotApplicable);
            vm.expectRevert(ACCFErrors.NotApplicableRefused.selector);
            vm.prank(assessor);
            statements.issue(s);
        }
        // a profile cannot declare them conditional either, nor leave them out and still claim the Baseline
        T.Requirement[] memory reqs = _baselineRequirements();
        reqs[19].conditional = true;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.BaselineConditional.selector, uint256(19), uint8(20)));
        profiles.publish(keccak256("soft"), "", true, bytes32(0), reqs);
    }

    function test_8_conditional_requirement_of_a_profile_can_be_not_applicable() public {
        T.Requirement[] memory base = _baselineRequirements();
        T.Requirement[] memory reqs = new T.Requirement[](28);
        for (uint256 i = 0; i < 27; ++i) {
            reqs[i] = base[i];
        }
        // an embodied-unit requirement, applicable under the profile's rule to units with actuators
        reqs[27] = T.Requirement(T.AXIS_INFRASTRUCTURE, 0, true, uint256(1) << 40);
        bytes32 embodied = profiles.publish(keccak256("embodied"), "", true, bytes32(0), reqs);
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.profileId = embodied;
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        bytes32 policy = statements.registerPolicy(p);

        uint256[3] memory masks = [INFRA, PROTO, ECON];
        for (uint8 axis = 0; axis < 3; ++axis) {
            T.StatementInput memory s = _statement(unit, axis, masks[axis], T.Result.Satisfied);
            s.profileId = embodied;
            vm.prank(assessor);
            statements.issue(s);
        }
        // the added requirement is open until it is answered one way or the other
        T.Evaluation memory e = statements.evaluate(unit, policy);
        _assertResult(e.axes[0], T.Result.Undetermined);
        assertEq(e.open, uint256(1) << 27);

        T.StatementInput memory na = _statement(unit, T.AXIS_INFRASTRUCTURE, uint256(1) << 27, T.Result.NotApplicable);
        na.profileId = embodied;
        _depend(na, (uint256(1) << 40) | T.DEP_BOUNDARY);
        vm.prank(assessor);
        statements.issue(na);
        e = statements.evaluate(unit, policy);
        assertTrue(e.cellComplete);
        assertEq(e.open, 0);

        // a statement that mixes it with a Baseline requirement cannot be "not applicable"
        na.coverage = (uint256(1) << 27) | 1;
        _depend(na, (uint256(1) << 40) | _dependencies(1));
        vm.expectRevert(ACCFErrors.NotApplicableRefused.selector);
        vm.prank(assessor);
        statements.issue(na);
    }

    /// 9. The manifest is unchanged and something outside it lapsed: ACCFAdapters.t.sol (revoked assertion,
    ///    suspended binding, overdue maintenance). Here: the statement's own validity and a control change.
    function test_9_unchanged_manifest_does_not_keep_a_conclusion_alive() public {
        _assessAll(assessor, unit);
        bytes32 root = units.unitOf(unit).manifestRoot;
        address next = makeAddr("next controller");
        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "", T0 + DAY);
        vm.prank(next);
        units.acceptControl(unit, bytes32(0), "");
        assertEq(units.unitOf(unit).manifestRoot, root);
        T.Evaluation memory e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_INAPPLICABLE);
        // who can dispose of funds and which authorizations hold has to be looked at again
        assertEq(e.open & (uint256(1) << 21), uint256(1) << 21);
        assertEq(e.open & (uint256(1) << 11), uint256(1) << 11);
    }

    /// 10. A changed model, and an assessment that leaves the model out of its dependencies to stay valid.
    function test_10_dependency_cannot_be_left_out_to_outlive_a_change() public {
        uint256 model = uint256(1) << T.SEC_INTELLIGENCE;
        uint256[3] memory dependent = [INFRA_MODEL, PROTO_MODEL, ECON_MODEL];
        for (uint8 axis = 0; axis < 3; ++axis) {
            T.StatementInput memory s = _statement(unit, axis, dependent[axis], T.Result.Satisfied);
            uint256 required = s.dependencies;
            s.dependencies = required & ~model;
            vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DependencyOmitted.selector, required, required & ~model));
            vm.prank(assessor);
            statements.issue(s);
        }
        // a profile cannot lower the minimum for its own requirements either
        T.Requirement[] memory reqs = _baselineRequirements();
        reqs[13].dependencies &= ~model;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.BaselineDependencyOmitted.selector, uint256(13), uint8(14)));
        profiles.publish(keccak256("blind to the model"), "", true, bytes32(0), reqs);
    }

    /// A group whose members are complete and that nobody can commit for.
    function test_complete_members_and_a_group_nobody_can_commit_for() public {
        bytes32 beta = _register(controller, "beta");
        bytes32 group = _registerRanked(controller, "group", 1);
        _assessAll(assessor, unit);
        _assessAll(assessor, beta);
        bytes32[2] memory members = [unit, beta];
        for (uint256 i = 0; i < 2; ++i) {
            vm.prank(controller);
            bytes32 proposal = units.proposeMembership(group, members[i], true, false, keccak256("terms"), "", T0 + DAY);
            vm.prank(controller);
            units.acceptMembership(proposal, false);
        }
        // the group's own assessment finds no arrangement for representation
        _issue(assessor, group, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, group, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        _issue(assessor, group, T.AXIS_PROTOCOL, PROTO & ~(uint256(1) << 11), T.Result.Satisfied);
        _issue(assessor, group, T.AXIS_PROTOCOL, uint256(1) << 11, T.Result.NotSatisfied);
        assertTrue(_eval(unit).cellComplete);
        assertTrue(_eval(beta).cellComplete);
        T.Evaluation memory e = _eval(group);
        _assertResult(e.axes[1], T.Result.NotSatisfied);
        assertFalse(e.cellComplete);
    }

    // requirements whose Baseline minimum includes the authorization configuration: classes 6, 12, 16, 17, 18,
    // 19, 22 and 23
    uint256 internal constant AUTHZ_BOUND =
        (1 << 5) | (1 << 11) | (1 << 15) | (1 << 16) | (1 << 17) | (1 << 18) | (1 << 21) | (1 << 22);

    /// 11. A statement prepared for one state is recorded as being about another.
    function test_11_a_statement_is_about_the_state_it_was_prepared_for() public {
        // the assessor prepares its three statements for the configuration it examined
        T.StatementInput memory infra = _statement(unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        T.StatementInput memory proto = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        T.StatementInput memory econ = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        // the unit changes its model before the statements are recorded
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 2);
        bytes32 current = units.dependencyDigest(unit, infra.dependencies);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.StateChanged.selector, infra.expectedDigest, current));
        vm.prank(assessor);
        statements.issue(infra);
        vm.expectRevert();
        vm.prank(assessor);
        statements.issue(proto);
        vm.expectRevert();
        vm.prank(assessor);
        statements.issue(econ);
        assertFalse(_eval(unit).cellComplete);

        // a change the statement does not depend on does not stand in its way
        T.StatementInput memory execution = _statement(unit, T.AXIS_INFRASTRUCTURE, 1, T.Result.Satisfied);
        _upgrade(controller, unit, "alpha", T.SCH_COMPOSITION, 2);
        vm.prank(assessor);
        statements.issue(execution);
    }

    /// 12. An authorization given for one kind of change carries another.
    function test_12_a_scope_does_not_carry_changes_outside_it() public {
        address maintainer = makeAddr("maintainer");
        vm.prank(controller);
        units.setOperator(unit, maintainer, T.SCOPE_MANIFEST, T0 + DAY);
        _setState(controller, unit, T.KIND_SUSPENSION, T.OperatingState.Suspended);
        T.TransitionInput memory repair = _transitionInput(T.KIND_REPAIR);
        repair.state = T.OperatingState.Active;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, maintainer));
        vm.prank(maintainer);
        units.transition(unit, repair);
        T.TransitionInput memory upgrade = _transitionInput(T.KIND_UPGRADE);
        upgrade.entries = new uint8[](1);
        upgrade.entryHashes = new bytes32[](1);
        upgrade.entries[0] = T.SEC_CAPABILITY;
        upgrade.entryHashes[0] = _entryHash("alpha", T.SEC_CAPABILITY, 2);
        upgrade.descriptorHash = keccak256("wider duties");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, maintainer));
        vm.prank(maintainer);
        units.transition(unit, upgrade);
    }

    /// 13. A membership the member declared it depends on ends, and the member's conclusions stand.
    function test_13_a_declared_dependency_on_a_group_outlives_the_removal() public {
        bytes32 group = _registerRanked(stranger, "provider group", 1);
        vm.prank(controller);
        bytes32 proposal = units.proposeMembership(group, unit, false, true, keccak256("compute for members"), "", T0 + DAY);
        vm.prank(stranger);
        units.acceptMembership(proposal, false);
        _assessAll(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        // the group removes the member; the member reports nothing
        vm.prank(stranger);
        units.endMembership(group, unit, true, false, keccak256("removed"), "");
        T.Evaluation memory e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_INAPPLICABLE);
    }

    /// 14. A change of who can act for a unit leaves the conclusions about its authority in force.
    function test_14_authorization_changes_reach_the_conclusions_that_depend_on_them() public {
        _assessEach(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        // a new recovery authority: the controller is the same, the authority is not
        vm.prank(controller);
        units.setRecovery(unit, makeAddr("recovery"));
        T.Evaluation memory e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.open, AUTHZ_BOUND);
        assertEq(e.flags, T.FLAG_INAPPLICABLE);

        // a grant made before the assessment lapses at its expiry, without any transaction
        bytes32 other = _register(controller, "beta");
        vm.prank(controller);
        units.setOperator(other, makeAddr("agent"), T.SCOPE_DERIVE, T0 + 10 * DAY);
        _assessEach(assessor, other);
        assertTrue(_eval(other).cellComplete);
        vm.warp(T0 + 10 * DAY + 1);
        e = _eval(other);
        assertFalse(e.cellComplete);
        assertEq(e.open, AUTHZ_BOUND);
        assertEq(e.flags, T.FLAG_AUTHORIZATION_LAPSED);
    }

    /// 15. A restored configuration revives the conclusions about the configuration it restores.
    /// Restoring an earlier configuration does not restore the current conclusions about it. The restored
    /// commitment is the same; health, permissions, resources and obligations during the change are not shown to
    /// be. The assessor confirms again, and may refer to the evidence of the earlier statements.
    function test_15_rollback_does_not_revive_conclusions() public {
        _assessSplit(assessor, unit);
        bytes32 earlier = statements.latestOf(unit, profileId, assessor, 1);
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 2);
        assertFalse(_eval(unit).cellComplete);
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 1);
        assertEq(units.unitOf(unit).manifestVersion, 3);
        assertEq(units.entryOf(unit, T.SEC_INTELLIGENCE), _entryHash("alpha", T.SEC_INTELLIGENCE, 1));
        T.Evaluation memory e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_INAPPLICABLE);

        // a reconfirmation that refers to the earlier statement's evidence restores the conclusion
        T.StatementInput memory s = _statement(unit, T.AXIS_INFRASTRUCTURE, INFRA_MODEL, T.Result.Satisfied);
        s.supersedes = earlier;
        s.evidenceHash = statements.statementOf(earlier).evidenceHash;
        vm.prank(assessor);
        statements.issue(s);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO_MODEL, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_ECONOMIC, ECON_MODEL, T.Result.Satisfied);
        assertTrue(_eval(unit).cellComplete);
    }

    /// 16. A dynamic reference that nobody read supports a unit reported cell-complete. The reference adapters
    ///     and failing adapters are covered in ACCFAdapters.t.sol, including adapters that use up their gas,
    ///     answer at length or report an expiry out of range.
    function test_16_unread_dynamic_evidence_does_not_make_a_unit_current() public {
        SupportingAdapter adapter = new SupportingAdapter();
        _assessAll(assessor, unit);
        T.StatementInput memory s = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        s.refs = new T.EvidenceRef[](1);
        s.refs[0] = T.EvidenceRef(address(adapter), address(adapter), keccak256("licence"), bytes32(0), true);
        vm.prank(assessor);
        statements.issue(s);
        bytes32 live = _policy(assessor, T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, true);
        assertTrue(statements.isCellComplete(unit, live));
        adapter.withdraw();
        // read: the reference lapsed
        assertFalse(statements.isCellComplete(unit, live));
        // not read: a snapshot, labelled as such, and not a current completeness
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.overall, T.Result.Satisfied);
        assertEq(e.flags, T.FLAG_EVIDENCE_UNVERIFIED);
        assertFalse(e.cellComplete);
    }

    /// 17. A grant renewed before its expiry keeps the old expiry, so that a unit assessed again with the renewed
    ///     grant cannot be cell-complete after the old expiry.
    /// The expiry that counts is the earliest among the grants in force: a renewal moves it, and the unit,
    /// assessed again with the renewed grant, stays cell-complete past the old expiry.
    function test_17_a_renewed_grant_restores_completeness_past_the_old_expiry() public {
        address agent = makeAddr("agent");
        vm.prank(controller);
        units.setOperator(unit, agent, T.SCOPE_DERIVE, T0 + DAY);
        _assessEach(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        vm.warp(T0 + DAY / 2);
        vm.prank(controller);
        units.setOperator(unit, agent, T.SCOPE_DERIVE, T0 + 30 * DAY);
        assertEq(units.unitOf(unit).authorizationExpiry, T0 + 30 * DAY);
        // the renewal changed the authorization configuration: assessed again with it
        assertFalse(_eval(unit).cellComplete);
        _assessEach(assessor, unit);
        vm.warp(T0 + DAY + 1);
        assertTrue(units.isAuthorized(unit, agent, T.SCOPE_DERIVE));
        T.Evaluation memory e = _eval(unit);
        assertTrue(e.cellComplete);
        assertEq(e.flags, 0);
        // without a renewal the grant in force lapses as before
        vm.warp(T0 + 30 * DAY + 1);
        e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_AUTHORIZATION_LAPSED);
    }

    /// 18. The authorization expiry stays at the expiry of a grant that was revoked, or passes over the earlier
    ///     expiry of another grant in force; or a grant is made that has already ended.
    function test_18_the_expiry_follows_the_grants_in_force() public {
        address first = makeAddr("first");
        address second = makeAddr("second");
        vm.startPrank(controller);
        units.setOperator(unit, first, T.SCOPE_DERIVE, T0 + DAY);
        units.setOperator(unit, second, T.SCOPE_CLAIM, T0 + 5 * DAY);
        assertEq(units.unitOf(unit).authorizationExpiry, T0 + DAY);
        // renewing the first grant leaves the second, which ends earlier, as the expiry
        units.setOperator(unit, first, T.SCOPE_DERIVE, T0 + 30 * DAY);
        assertEq(units.unitOf(unit).authorizationExpiry, T0 + 5 * DAY);
        // revoking the second removes its expiry
        units.setOperator(unit, second, 0, 0);
        assertEq(units.unitOf(unit).authorizationExpiry, T0 + 30 * DAY);
        vm.stopPrank();
        _assessEach(assessor, unit);
        vm.warp(T0 + 5 * DAY + 1);
        assertTrue(_eval(unit).cellComplete);
        // revoking the last grant leaves no expiry at all
        vm.prank(controller);
        units.setOperator(unit, first, 0, 0);
        assertEq(units.unitOf(unit).authorizationExpiry, 0);
        _assessEach(assessor, unit);
        vm.warp(T0 + 60 * DAY);
        assertTrue(_eval(unit).cellComplete);
        // a grant that has already ended cannot be made
        vm.prank(controller);
        vm.expectRevert(ACCFErrors.InvalidExpiry.selector);
        units.setOperator(unit, first, T.SCOPE_DERIVE, T0 + DAY);
    }

    /// 19. A statement survives the expiry of a grant because it reaches the authorization configuration only
    ///     through a declared relation.
    function test_19_a_lapse_reaches_through_declared_relations() public {
        // the execution supply declares that it relies on the authorization configuration
        T.TransitionInput memory input = _transitionInput(T.KIND_UPGRADE);
        input.relationEntries = new uint8[](1);
        input.relationMasks = new uint256[](1);
        input.relationEntries[0] = T.SEC_EXECUTION;
        input.relationMasks[0] = T.DEP_AUTHORIZATION;
        vm.startPrank(controller);
        units.transition(unit, input);
        units.setOperator(unit, makeAddr("agent"), T.SCOPE_DERIVE, T0 + DAY);
        vm.stopPrank();
        // class 1 names the execution supply and the boundary only
        bytes32 id = _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, 1, T.Result.Satisfied);
        (bool applicable, uint32 flags) = statements.applicability(id, false);
        assertTrue(applicable);
        assertEq(flags, 0);
        vm.warp(T0 + DAY + 1);
        (applicable, flags) = statements.applicability(id, false);
        assertFalse(applicable);
        assertEq(flags, T.FLAG_AUTHORIZATION_LAPSED);
    }

    /// 20. A snapshot that the policy's conflict rule passes over keeps a unit from being cell-complete; or a
    ///     snapshot that is the only support of a requirement makes a unit cell-complete.
    function test_20_an_unadopted_snapshot_gains_no_veto() public {
        SupportingAdapter adapter = new SupportingAdapter();
        bytes32 priority = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_AXIS, T.CONFLICT_PRIORITY);
        _assessAll(assessor, unit);
        assertTrue(statements.isCellComplete(unit, priority));
        // the second assessor disagrees on one requirement, on evidence this policy does not read
        T.StatementInput memory s = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.NotSatisfied);
        s.refs = new T.EvidenceRef[](1);
        s.refs[0] = T.EvidenceRef(address(adapter), address(adapter), keccak256("licence"), bytes32(0), true);
        vm.prank(assessor2);
        statements.issue(s);
        T.Evaluation memory e = statements.evaluate(unit, priority);
        _assertResult(e.overall, T.Result.Satisfied);
        assertEq(e.open, 0);
        // the snapshot is reported, and it does not decide
        assertEq(e.flags, T.FLAG_EVIDENCE_UNVERIFIED);
        assertTrue(e.cellComplete);

        // when the snapshot is the support the policy adopts, the unit is not current
        bytes32 reversed = _policy2(assessor2, 7, assessor, 7, T.MIX_PER_AXIS, T.CONFLICT_PRIORITY);
        T.StatementInput memory t = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        t.refs = s.refs;
        vm.prank(assessor2);
        statements.issue(t);
        e = statements.evaluate(unit, reversed);
        _assertResult(e.overall, T.Result.Satisfied);
        assertEq(e.flags, T.FLAG_EVIDENCE_UNVERIFIED);
        // the first assessor's verified support still stands behind it
        assertTrue(e.cellComplete);
        // a snapshot alone is not enough
        bytes32 alone = _policy(assessor2, T.MIX_PER_AXIS, T.CONFLICT_PRIORITY, false);
        _assessAll(assessor2, unit);
        assertTrue(statements.isCellComplete(unit, alone));
        T.StatementInput memory v = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        v.refs = s.refs;
        v.evidenceHash = keccak256("protocol evidence, licence not read");
        vm.prank(assessor2);
        statements.issue(v);
        e = statements.evaluate(unit, alone);
        _assertResult(e.overall, T.Result.Satisfied);
        assertFalse(e.cellComplete);
    }

    /// 21. A statement lapses because of a grant that had expired before it was issued.
    /// A statement depends on the grants in force when it was issued. A grant that expired without being revoked
    /// is no longer in force: a statement made afterwards is not affected by it, and lapses only when a grant in
    /// force at its issuance expires.
    function test_21_an_expired_grant_reaches_only_the_statements_issued_while_it_was_in_force() public {
        vm.startPrank(controller);
        units.setOperator(unit, makeAddr("short"), T.SCOPE_DERIVE, T0 + DAY);
        units.setOperator(unit, makeAddr("long"), T.SCOPE_CLAIM, T0 + 10 * DAY);
        vm.stopPrank();
        _assessEach(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        // the short grant expires without being revoked: what was assessed with it in force lapses
        vm.warp(T0 + DAY + 1);
        T.Evaluation memory e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_AUTHORIZATION_LAPSED);
        assertEq(units.unitOf(unit).authorizationExpiry, T0 + 10 * DAY);
        // assessed again without any change: the expired grant is not in force and does not reach the new statements
        _assessEach(assessor, unit);
        e = _eval(unit);
        assertTrue(e.cellComplete);
        assertEq(e.flags, 0);
        // the grant that was in force at their issuance still does
        vm.warp(T0 + 10 * DAY + 1);
        e = _eval(unit);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_AUTHORIZATION_LAPSED);
        assertEq(units.unitOf(unit).authorizationExpiry, 0);
        // with no grant in force, a new assessment stands
        _assessEach(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        vm.warp(T0 + 60 * DAY);
        assertTrue(_eval(unit).cellComplete);
    }

    /// 22. Grants that have expired keep a new grant from being made.
    function test_22_expired_grants_leave_the_grants_in_force_at_the_next_change() public {
        vm.startPrank(controller);
        for (uint256 i = 0; i < 16; ++i) {
            units.setOperator(unit, address(uint160(0x1000 + i)), T.SCOPE_CLAIM, uint48(T0 + DAY));
        }
        vm.warp(T0 + DAY + 1);
        // sixteen grants made, none in force: a seventeenth operator can be granted
        units.setOperator(unit, address(0x2000), T.SCOPE_CLAIM, T0 + 5 * DAY);
        vm.stopPrank();
        assertEq(units.unitOf(unit).authorizationExpiry, T0 + 5 * DAY);
        (uint256 scopes, uint48 validUntil) = units.operatorOf(unit, address(0x1000));
        assertEq(scopes, 0);
        assertEq(validUntil, 0);
        assertTrue(units.isAuthorized(unit, address(0x2000), T.SCOPE_CLAIM));
        assertFalse(units.isAuthorized(unit, address(0x1000), T.SCOPE_CLAIM));
    }

    /// 23. A statement counts for a requirement although its observation window ended longer ago, or lasted less,
    /// than the policy accepts for that requirement.
    /// The age of a statement runs from its issuance, the age of what it reports from the end of its window. A
    /// statement issued today about a period that ended long ago is new, and what it reports is old; a statement
    /// about one favourable hour is new and recent, and what it reports is not sustained.
    function test_23_a_window_outside_the_policy_limit_does_not_count_for_that_requirement() public {
        // Class 21 is requirement 20 of the test profile; the policy accepts a window that ended up to 90 days ago
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        p.maxAge = 30 * DAY;
        p.windowLimits = new T.WindowLimit[](1);
        p.windowLimits[0] = T.WindowLimit(uint256(1) << 20, 90 * DAY, 0);
        bytes32 limited = statements.registerPolicy(p);

        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        // issued today about a period that ended 180 days ago
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.observedFrom = T0 - 270 * DAY;
        s.observedTo = T0 - 180 * DAY;
        vm.prank(assessor);
        statements.issue(s);

        // the statement is new, so the age of statements does not stop it; its window is too old for requirement 20
        T.Evaluation memory e = statements.evaluate(unit, limited);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_WINDOW);
        assertEq(e.open, uint256(1) << 20);
        _assertResult(e.axes[2], T.Result.Undetermined);
        // it still counts for the other requirements it covers, and for a consumer that sets no such limit
        assertTrue(statements.isCellComplete(unit, policyId));

        // a statement about a period that ended 89 days ago counts, until that period is older than 90 days
        s = _statement(unit, T.AXIS_ECONOMIC, uint256(1) << 20, T.Result.Satisfied);
        s.observedFrom = T0 - 179 * DAY;
        s.observedTo = T0 - 89 * DAY;
        vm.prank(assessor);
        statements.issue(s);
        assertTrue(statements.isCellComplete(unit, limited));
        vm.warp(T0 + DAY);
        assertTrue(statements.isCellComplete(unit, limited));
        vm.warp(T0 + DAY + 1);
        e = statements.evaluate(unit, limited);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_WINDOW);
        assertEq(e.open, uint256(1) << 20);
        assertTrue(statements.isCellComplete(unit, policyId));

        // a policy that asks for a window of at least 90 days on Class 21, ended within 30 days
        p.windowLimits[0] = T.WindowLimit(uint256(1) << 20, 30 * DAY, 90 * DAY);
        bytes32 sustained = statements.registerPolicy(p);
        // a recent profitable hour does not count for requirement 20
        s = _statement(unit, T.AXIS_ECONOMIC, uint256(1) << 20, T.Result.Satisfied);
        s.observedFrom = uint48(block.timestamp) - 1 hours;
        s.observedTo = uint48(block.timestamp);
        vm.prank(assessor);
        statements.issue(s);
        e = statements.evaluate(unit, sustained);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_WINDOW);
        assertEq(e.open, uint256(1) << 20);
        assertTrue(statements.isCellComplete(unit, policyId));
        // a window of 90 days that ended within 30 days does
        s.observedFrom = uint48(block.timestamp) - 90 * DAY;
        vm.prank(assessor);
        statements.issue(s);
        assertTrue(statements.isCellComplete(unit, sustained));
    }
}
