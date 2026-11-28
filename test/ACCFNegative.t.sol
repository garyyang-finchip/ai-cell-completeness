// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-9999/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-9999/contracts/ACCFErrors.sol";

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
        na.dependencies = uint256(1) << 40;
        vm.prank(assessor);
        statements.issue(na);
        e = statements.evaluate(unit, policy);
        assertTrue(e.cellComplete);
        assertEq(e.open, 0);

        // a statement that mixes it with a Baseline requirement cannot be "not applicable"
        na.coverage = (uint256(1) << 27) | 1;
        na.dependencies = (uint256(1) << 40) | 1;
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

    /// Restoring an earlier configuration restores what was stated about that configuration, inside its validity.
    function test_rollback_restores_the_statements_of_the_restored_configuration() public {
        _assessAll(assessor, unit);
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 2);
        assertFalse(_eval(unit).cellComplete);
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 1);
        assertTrue(_eval(unit).cellComplete);
        assertEq(units.unitOf(unit).manifestVersion, 3);
    }
}
