// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-8523/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-8523/contracts/ACCFErrors.sol";
import {IACCFStatements} from "../assets/erc-8523/contracts/interfaces/IACCFStatements.sol";

/// @notice Statements, policies and the derived view.
contract ACCFStatementsTest is ACCFBase {
    bytes32 internal unit;

    function setUp() public override {
        super.setUp();
        unit = _register(controller, "alpha");
    }

    // ---------------------------------------------------------------------
    // Issuance
    // ---------------------------------------------------------------------

    function test_statement_record() public {
        T.StatementInput memory input = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        vm.prank(assessor);
        bytes32 id = statements.issue(input);
        T.Statement memory s = statements.statementOf(id);
        assertEq(s.unitId, unit);
        assertEq(s.profileId, profileId);
        assertEq(s.assessor, assessor);
        assertEq(s.axis, T.AXIS_ECONOMIC);
        _assertResult(s.result, T.Result.Satisfied);
        assertEq(s.issuedAt, T0);
        assertEq(s.manifestVersion, 1);
        assertEq(s.boundaryVersion, 1);
        assertEq(s.controlVersion, 1);
        assertEq(s.coverage, ECON);
        assertEq(s.dependencies, input.dependencies);
        assertEq(s.dependencyDigest, units.dependencyDigest(unit, input.dependencies));
        assertEq(s.manifestRoot, units.unitOf(unit).manifestRoot);
        assertEq(s.methodId, METHOD);
        assertEq(s.observedFrom, T0 - 30 * DAY);
        assertEq(s.observedTo, T0);
        assertEq(s.validUntil, T0 + 90 * DAY);
        assertEq(s.revokedAt, 0);
        for (uint256 i = 19; i < 27; ++i) {
            assertEq(statements.latestOf(unit, profileId, assessor, i), id);
        }
        assertEq(statements.latestOf(unit, profileId, assessor, 18), bytes32(0));
        assertEq(statements.units(), address(units));
        assertEq(statements.profiles(), address(profiles));
    }

    function test_issue_refuses_omitted_dependency() public {
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON_MODEL, T.Result.Satisfied);
        uint256 required = s.dependencies;
        s.dependencies = required & ~(uint256(1) << T.SEC_INTELLIGENCE);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DependencyOmitted.selector, required, s.dependencies));
        vm.prank(assessor);
        statements.issue(s);

        // an assessor may depend on more than the profile asks for
        _depend(s, required | (uint256(1) << T.SEC_STATE));
        vm.prank(assessor);
        bytes32 id = statements.issue(s);
        _upgrade(controller, unit, "alpha", T.SEC_STATE, 2);
        (bool applicable, uint32 flags) = statements.applicability(id, false);
        assertFalse(applicable);
        assertEq(flags, T.FLAG_INAPPLICABLE);

        s.dependencies = required | (uint256(1) << 250);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidDependencies.selector, s.dependencies));
        vm.prank(assessor);
        statements.issue(s);
    }

    function test_issue_refuses_coverage_off_axis_or_empty() public {
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.axis = T.AXIS_PROTOCOL;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.CoverageOffAxis.selector, ECON));
        vm.prank(assessor);
        statements.issue(s);
        s.coverage = 0;
        vm.expectRevert(ACCFErrors.EmptyCoverage.selector);
        vm.prank(assessor);
        statements.issue(s);
    }

    function test_issue_refuses_unknown_unit_or_profile() public {
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.profileId = keccak256("none");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownProfile.selector, keccak256("none")));
        vm.prank(assessor);
        statements.issue(s);
        s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.unitId = keccak256("none");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownUnit.selector, keccak256("none")));
        vm.prank(assessor);
        statements.issue(s);
    }

    function test_issue_refuses_bad_window_validity_and_evidence() public {
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.observedFrom = T0;
        s.observedTo = T0 - 1;
        vm.expectRevert(ACCFErrors.InvalidWindow.selector);
        vm.prank(assessor);
        statements.issue(s);
        s.observedTo = T0 + 1; // a window cannot end in the future
        vm.expectRevert(ACCFErrors.InvalidWindow.selector);
        vm.prank(assessor);
        statements.issue(s);

        s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.validUntil = T0;
        vm.expectRevert(ACCFErrors.InvalidValidity.selector);
        vm.prank(assessor);
        statements.issue(s);

        s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.evidenceHash = bytes32(0);
        vm.expectRevert(ACCFErrors.DetailsRequired.selector);
        vm.prank(assessor);
        statements.issue(s);

        s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.refs = new T.EvidenceRef[](9);
        vm.expectRevert(ACCFErrors.TooManyReferences.selector);
        vm.prank(assessor);
        statements.issue(s);
    }

    function test_satisfied_needs_the_entries_it_depends_on() public {
        // a unit that committed no composition scheme
        T.UnitInput memory input = _unitInput("beta");
        input.entries = new uint8[](11);
        input.entryHashes = new bytes32[](11);
        for (uint8 i = 0; i < 11; ++i) {
            input.entries[i] = i;
            input.entryHashes[i] = _entryHash("beta", i, 1);
        }
        vm.prank(controller);
        bytes32 beta = units.register(input);

        T.StatementInput memory s = _statement(beta, T.AXIS_INFRASTRUCTURE, uint256(1) << 9, T.Result.Satisfied);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.EntryMissing.selector, uint256(1) << T.SCH_COMPOSITION));
        vm.prank(assessor);
        statements.issue(s);
        // the absence can be stated as what it is
        s.result = T.Result.NotSatisfied;
        vm.prank(assessor);
        statements.issue(s);
        _assertResult(_eval(beta).axes[0], T.Result.NotSatisfied);
    }

    function test_supersedes_links_own_statements_only() public {
        bytes32 first = _issue(assessor, unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.NotSatisfied);
        s.supersedes = first;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidSupersedes.selector, first));
        vm.prank(assessor2);
        statements.issue(s);
        vm.prank(assessor);
        bytes32 second = statements.issue(s);
        assertEq(statements.statementOf(second).supersedes, first);
        // the earlier record is kept as issued
        _assertResult(statements.statementOf(first).result, T.Result.Satisfied);
        assertEq(statements.latestOf(unit, profileId, assessor, 20), second);
    }

    function test_revocation() public {
        _assessAll(assessor, unit);
        bytes32 id = statements.latestOf(unit, profileId, assessor, 0);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAssessor.selector, id, stranger));
        vm.prank(stranger);
        statements.revoke(id, keccak256("reason"));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownStatement.selector, keccak256("none")));
        statements.revoke(keccak256("none"), keccak256("reason"));

        vm.warp(T0 + 5);
        vm.prank(assessor);
        statements.revoke(id, keccak256("evidence was wrong"));
        T.Statement memory s = statements.statementOf(id);
        assertEq(s.revokedAt, T0 + 5);
        assertEq(s.revocationReason, keccak256("evidence was wrong"));
        _assertResult(s.result, T.Result.Satisfied); // the record keeps what was stated

        T.Evaluation memory e = _eval(unit);
        _assertResult(e.axes[0], T.Result.Undetermined);
        assertFalse(e.cellComplete);
        assertEq(e.open, INFRA);
        assertEq(e.flags, T.FLAG_REVOKED);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyRevoked.selector, id));
        vm.prank(assessor);
        statements.revoke(id, keccak256("again"));
    }

    function test_batch() public {
        T.StatementInput[] memory batch = new T.StatementInput[](3);
        batch[0] = _statement(unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        batch[1] = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        batch[2] = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        vm.prank(assessor);
        bytes32[] memory ids = statements.issueBatch(batch);
        assertEq(ids.length, 3);
        assertTrue(_eval(unit).cellComplete);
    }

    // ---------------------------------------------------------------------
    // Derived view: the conjunction
    // ---------------------------------------------------------------------

    function test_one_failed_requirement_fails_its_axis_and_the_whole() public {
        _assessAll(assessor, unit);
        // the unit earns more than it costs and cannot pay what falls due
        _issue(assessor, unit, T.AXIS_ECONOMIC, uint256(1) << 21, T.Result.NotSatisfied);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.axes[0], T.Result.Satisfied);
        _assertResult(e.axes[1], T.Result.Satisfied);
        _assertResult(e.axes[2], T.Result.NotSatisfied);
        _assertResult(e.overall, T.Result.NotSatisfied);
        assertFalse(e.cellComplete);
        assertEq(e.open, uint256(1) << 21);
    }

    function test_no_axis_offsets_another() public {
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.axes[1], T.Result.Undetermined);
        _assertResult(e.overall, T.Result.Undetermined);
        // rules installed and not bound into the execution paths
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO & ~(uint256(1) << 12), T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, uint256(1) << 12, T.Result.NotSatisfied);
        e = _eval(unit);
        _assertResult(e.axes[1], T.Result.NotSatisfied);
        _assertResult(e.overall, T.Result.NotSatisfied);
    }

    function test_an_assessor_can_state_that_it_cannot_determine() public {
        _assessAll(assessor, unit);
        _issue(assessor, unit, T.AXIS_ECONOMIC, uint256(1) << 20, T.Result.Undetermined);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.axes[2], T.Result.Undetermined);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.open, uint256(1) << 20);
        assertEq(e.flags, 0);
    }

    function test_latest_statement_of_an_assessor_governs_what_it_covers() public {
        _assessAll(assessor, unit);
        bytes32 whole = statements.latestOf(unit, profileId, assessor, 19);
        bytes32 narrow = _issue(assessor, unit, T.AXIS_ECONOMIC, uint256(1) << 20, T.Result.NotSatisfied);
        assertEq(statements.latestOf(unit, profileId, assessor, 20), narrow);
        assertEq(statements.latestOf(unit, profileId, assessor, 19), whole);
        _assertResult(_eval(unit).axes[2], T.Result.NotSatisfied);
        _issue(assessor, unit, T.AXIS_ECONOMIC, uint256(1) << 20, T.Result.Satisfied);
        assertTrue(_eval(unit).cellComplete);
    }

    // ---------------------------------------------------------------------
    // Derived view: time
    // ---------------------------------------------------------------------

    function test_statements_expire() public {
        _assessAll(assessor, unit);
        vm.warp(T0 + 90 * DAY - 1);
        assertTrue(_eval(unit).cellComplete);
        vm.warp(T0 + 90 * DAY);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.overall, T.Result.Undetermined);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_STALE);
        assertEq(e.open, INFRA | PROTO | ECON);
        (bool applicable, uint32 flags) = statements.applicability(statements.latestOf(unit, profileId, assessor, 0), false);
        assertFalse(applicable);
        assertEq(flags, T.FLAG_STALE);
    }

    function test_policy_can_ask_for_fresher_statements() public {
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        p.maxAge = 7 * DAY;
        bytes32 strict = statements.registerPolicy(p);
        _assessAll(assessor, unit);
        vm.warp(T0 + 7 * DAY);
        assertTrue(statements.isCellComplete(unit, strict));
        vm.warp(T0 + 7 * DAY + 1);
        assertFalse(statements.isCellComplete(unit, strict));
        assertEq(statements.evaluate(unit, strict).flags, T.FLAG_STALE);
        // the same statements still serve a consumer that asks for less
        assertTrue(statements.isCellComplete(unit, policyId));
    }

    function test_policy_can_limit_the_age_of_observation_windows_per_requirement() public {
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        // the economic axis within a year, requirement 20 within 60 days and, named again, within 30 days
        p.windowLimits = new T.WindowLimit[](3);
        p.windowLimits[0] = T.WindowLimit(ECON, 365 * DAY, 0);
        p.windowLimits[1] = T.WindowLimit(uint256(1) << 20, 60 * DAY, 0);
        p.windowLimits[2] = T.WindowLimit((uint256(1) << 20) | (uint256(1) << 22), 30 * DAY, 0);
        bytes32 limited = statements.registerPolicy(p);
        T.Policy memory stored = statements.policyOf(limited);
        assertEq(stored.windowLimits.length, 3);
        assertEq(stored.windowLimits[1].requirements, uint256(1) << 20);
        assertEq(stored.windowLimits[1].maxAge, 60 * DAY);

        _assessAll(assessor, unit); // windows end at T0
        vm.warp(T0 + 30 * DAY);
        assertTrue(statements.isCellComplete(unit, limited));
        // the smallest limit that names a requirement applies to it
        vm.warp(T0 + 30 * DAY + 1);
        T.Evaluation memory e = statements.evaluate(unit, limited);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_WINDOW);
        assertEq(e.open, (uint256(1) << 20) | (uint256(1) << 22));
        _assertResult(e.axes[0], T.Result.Satisfied);
        _assertResult(e.axes[1], T.Result.Satisfied);
        _assertResult(e.axes[2], T.Result.Undetermined);
        // the statements themselves still apply
        assertTrue(statements.isCellComplete(unit, policyId));
        (bool applicable,) = statements.applicability(statements.latestOf(unit, profileId, assessor, 20), false);
        assertTrue(applicable);
    }

    function test_policy_takes_the_largest_minimum_duration_of_the_limits_naming_a_requirement() public {
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        // the economic axis over at least a week, requirement 22 over at least 30 days
        p.windowLimits = new T.WindowLimit[](2);
        p.windowLimits[0] = T.WindowLimit(ECON, 0, 7 * DAY);
        p.windowLimits[1] = T.WindowLimit(uint256(1) << 22, 0, 30 * DAY);
        bytes32 limited = statements.registerPolicy(p);
        T.Policy memory stored = statements.policyOf(limited);
        assertEq(stored.windowLimits[1].minDuration, 30 * DAY);
        assertEq(stored.windowLimits[1].maxAge, 0);

        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        // a window of 10 days meets the week and not the 30 days
        T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.observedFrom = uint48(block.timestamp) - 10 * DAY;
        s.observedTo = uint48(block.timestamp);
        vm.prank(assessor);
        statements.issue(s);
        T.Evaluation memory e = statements.evaluate(unit, limited);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_WINDOW);
        assertEq(e.open, uint256(1) << 22);
        // with no maximum age the window may end long ago, and still has to last long enough
        s.observedFrom = uint48(block.timestamp) - 400 * DAY;
        s.observedTo = uint48(block.timestamp) - 300 * DAY;
        vm.prank(assessor);
        statements.issue(s);
        assertTrue(statements.isCellComplete(unit, limited));
    }

    function test_policy_takes_the_smallest_maximum_age_in_either_order_of_the_limits() public {
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        // a limit with a maximum age and a limit with only a minimum duration name Class 21; a limit without a
        // maximum age does not take part in choosing the smallest one, so both bounds hold in either order
        for (uint256 order = 0; order < 2; ++order) {
            T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
            p.assessors = new T.AssessorRule[](1);
            p.assessors[0] = T.AssessorRule(assessor, 7);
            p.windowLimits = new T.WindowLimit[](2);
            p.windowLimits[order] = T.WindowLimit(uint256(1) << 20, 30 * DAY, 0);
            p.windowLimits[1 - order] = T.WindowLimit(uint256(1) << 20, 0, 90 * DAY);
            bytes32 limited = statements.registerPolicy(p);
            assertEq(statements.policyOf(limited).windowLimits[order].maxAge, 30 * DAY);
            assertEq(statements.policyOf(limited).windowLimits[1 - order].maxAge, 0);

            // a window of 100 days that ended 40 days ago is too old for Class 21
            T.StatementInput memory s = _statement(unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
            s.observedFrom = uint48(block.timestamp) - 140 * DAY;
            s.observedTo = uint48(block.timestamp) - 40 * DAY;
            vm.prank(assessor);
            statements.issue(s);
            T.Evaluation memory e = statements.evaluate(unit, limited);
            assertFalse(e.cellComplete);
            assertEq(e.flags, T.FLAG_WINDOW);
            assertEq(e.open, uint256(1) << 20);

            // a window of 10 days that ended now is too short for it
            s.observedFrom = uint48(block.timestamp) - 10 * DAY;
            s.observedTo = uint48(block.timestamp);
            vm.prank(assessor);
            statements.issue(s);
            e = statements.evaluate(unit, limited);
            assertFalse(e.cellComplete);
            assertEq(e.flags, T.FLAG_WINDOW);
            assertEq(e.open, uint256(1) << 20);

            // a window of 100 days that ended 10 days ago meets both
            s.observedFrom = uint48(block.timestamp) - 110 * DAY;
            s.observedTo = uint48(block.timestamp) - 10 * DAY;
            vm.prank(assessor);
            statements.issue(s);
            assertTrue(statements.isCellComplete(unit, limited));
        }
    }

    function test_policy_refuses_malformed_window_limits() public {
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        p.windowLimits = new T.WindowLimit[](1);
        p.windowLimits[0] = T.WindowLimit(0, 30 * DAY, 0);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector); // names no requirement
        statements.registerPolicy(p);
        p.windowLimits[0] = T.WindowLimit(uint256(1) << 27, 30 * DAY, 0);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector); // names a requirement the profile does not have
        statements.registerPolicy(p);
        p.windowLimits[0] = T.WindowLimit(uint256(1) << 20, 0, 0);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector); // no bound
        statements.registerPolicy(p);
        p.windowLimits = new T.WindowLimit[](9);
        for (uint256 i = 0; i < 9; ++i) {
            p.windowLimits[i] = T.WindowLimit(uint256(1) << i, 0, 30 * DAY);
        }
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector); // more than eight
        statements.registerPolicy(p);
        T.WindowLimit[] memory eight = new T.WindowLimit[](8);
        for (uint256 i = 0; i < 8; ++i) {
            eight[i] = p.windowLimits[i];
        }
        p.windowLimits = eight;
        statements.registerPolicy(p); // eight are accepted
    }

    function test_policy_can_restrict_methods() public {
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        p.methods = new bytes32[](2);
        p.methods[0] = keccak256("audited method, version 3");
        p.methods[1] = keccak256("audited method, version 4");
        bytes32 strict = statements.registerPolicy(p);
        _assessAll(assessor, unit);
        T.Evaluation memory e = statements.evaluate(unit, strict);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_METHOD);

        T.StatementInput memory s = _statement(unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        s.methodId = p.methods[1];
        vm.prank(assessor);
        statements.issue(s);
        _assertResult(statements.evaluate(unit, strict).axes[0], T.Result.Satisfied);
    }

    function test_policy_decides_which_operating_states_it_accepts() public {
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        p.acceptedStates = uint8(1 << uint8(T.OperatingState.Active)) | uint8(1 << uint8(T.OperatingState.Degraded));
        bytes32 tolerant = statements.registerPolicy(p);
        _assessAll(assessor, unit);
        _setState(controller, unit, T.KIND_SUSPENSION, T.OperatingState.Degraded);
        assertFalse(statements.isCellComplete(unit, policyId));
        assertTrue(statements.isCellComplete(unit, tolerant));
    }

    // ---------------------------------------------------------------------
    // Derived view: several assessors
    // ---------------------------------------------------------------------

    function test_single_assessor_policy_refuses_assembled_support() public {
        // one assessor supports two axes, another the third
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(assessor2, unit, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);

        bytes32 single = _policy2(assessor, 7, assessor2, 7, T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED);
        T.Evaluation memory e = statements.evaluate(unit, single);
        // every axis has support, and no one assessor supports the whole
        _assertResult(e.axes[0], T.Result.Satisfied);
        _assertResult(e.axes[1], T.Result.Satisfied);
        _assertResult(e.axes[2], T.Result.Satisfied);
        _assertResult(e.overall, T.Result.Undetermined);
        assertFalse(e.cellComplete);
        assertEq(e.open, 0);

        // a consumer that states it accepts one assessor per axis gets a different view of the same records
        bytes32 perAxis = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_AXIS, T.CONFLICT_UNDETERMINED);
        assertTrue(statements.isCellComplete(unit, perAxis));
    }

    function test_per_axis_policy_needs_one_assessor_per_axis() public {
        // the economic axis is supported in two halves by two assessors
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_ECONOMIC, ECON & ~ECON_MODEL, T.Result.Satisfied);
        _issue(assessor2, unit, T.AXIS_ECONOMIC, ECON_MODEL, T.Result.Satisfied);

        bytes32 perAxis = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_AXIS, T.CONFLICT_UNDETERMINED);
        T.Evaluation memory e = statements.evaluate(unit, perAxis);
        _assertResult(e.axes[2], T.Result.Undetermined);
        assertFalse(e.cellComplete);
        bytes32 perRequirement = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_REQUIREMENT, T.CONFLICT_UNDETERMINED);
        assertTrue(statements.isCellComplete(unit, perRequirement));
    }

    function test_assessor_accepted_for_some_axes_only() public {
        _assessAll(assessor2, unit);
        // the consumer takes this assessor's word on the economic axis only
        bytes32 narrow = _policy2(assessor, 3, assessor2, 4, T.MIX_PER_AXIS, T.CONFLICT_UNDETERMINED);
        T.Evaluation memory e = statements.evaluate(unit, narrow);
        _assertResult(e.axes[0], T.Result.Undetermined);
        _assertResult(e.axes[1], T.Result.Undetermined);
        _assertResult(e.axes[2], T.Result.Satisfied);
        assertEq(e.open, INFRA | PROTO);
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        assertTrue(statements.isCellComplete(unit, narrow));
    }

    function test_conflict_rules() public {
        _assessAll(assessor, unit);
        _issue(assessor2, unit, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(assessor2, unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(assessor2, unit, T.AXIS_ECONOMIC, ECON, T.Result.NotSatisfied);

        // contradicting accepted assessors: undetermined, and reported as a conflict
        bytes32 strict = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_AXIS, T.CONFLICT_UNDETERMINED);
        T.Evaluation memory e = statements.evaluate(unit, strict);
        _assertResult(e.axes[2], T.Result.Undetermined);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.flags, T.FLAG_CONFLICT);

        // priority: the consumer ranked its assessors beforehand
        bytes32 first = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_AXIS, T.CONFLICT_PRIORITY);
        assertTrue(statements.isCellComplete(unit, first));
        bytes32 second = _policy2(assessor2, 7, assessor, 7, T.MIX_PER_AXIS, T.CONFLICT_PRIORITY);
        e = statements.evaluate(unit, second);
        _assertResult(e.overall, T.Result.NotSatisfied);
        assertEq(e.flags, 0);

        // unanimity: one finding against is enough, and silence is not agreement
        bytes32 unanimous = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_AXIS, T.CONFLICT_UNANIMOUS);
        _assertResult(statements.evaluate(unit, unanimous).overall, T.Result.NotSatisfied);
        address silent = makeAddr("silent assessor");
        bytes32 third = _policy2(assessor, 7, silent, 7, T.MIX_PER_AXIS, T.CONFLICT_UNANIMOUS);
        _assertResult(statements.evaluate(unit, third).overall, T.Result.Undetermined);

        // the same rules hold under the other two mixing modes
        bytes32 single = _policy2(assessor, 7, assessor2, 7, T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED);
        e = statements.evaluate(unit, single);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.flags, T.FLAG_CONFLICT);
        bytes32 perRequirement = _policy2(assessor, 7, assessor2, 7, T.MIX_PER_REQUIREMENT, T.CONFLICT_UNDETERMINED);
        e = statements.evaluate(unit, perRequirement);
        _assertResult(e.axes[2], T.Result.Undetermined);
        assertEq(e.flags, T.FLAG_CONFLICT);
        single = _policy2(assessor2, 7, assessor, 7, T.MIX_SINGLE_ASSESSOR, T.CONFLICT_PRIORITY);
        _assertResult(statements.evaluate(unit, single).overall, T.Result.NotSatisfied);
    }

    function test_a_later_statement_of_one_assessor_does_not_override_another() public {
        _assessAll(assessor, unit);
        assertTrue(_eval(unit).cellComplete);
        // an account the consumer never accepted states the opposite, later
        _issue(stranger, unit, T.AXIS_ECONOMIC, ECON, T.Result.NotSatisfied);
        assertTrue(_eval(unit).cellComplete);
        assertEq(_eval(unit).flags, 0);
    }

    // ---------------------------------------------------------------------
    // Policies
    // ---------------------------------------------------------------------

    function test_policy_record() public {
        T.PolicyInput memory p = _policyInput(T.MIX_PER_AXIS, T.CONFLICT_PRIORITY, true);
        p.assessors = new T.AssessorRule[](2);
        p.assessors[0] = T.AssessorRule(assessor, 3);
        p.assessors[1] = T.AssessorRule(assessor2, 4);
        p.maxAge = 30 * DAY;
        vm.prank(consumer);
        bytes32 id = statements.registerPolicy(p);
        T.Policy memory stored = statements.policyOf(id);
        assertEq(stored.owner, consumer);
        assertEq(stored.profileId, profileId);
        assertEq(stored.maxAge, 30 * DAY);
        assertEq(stored.mixing, T.MIX_PER_AXIS);
        assertEq(stored.conflictRule, T.CONFLICT_PRIORITY);
        assertTrue(stored.liveEvidence);
        assertEq(stored.assessors.length, 2);
        assertEq(stored.assessors[1].assessor, assessor2);
        assertEq(stored.assessors[1].axes, 4);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownPolicy.selector, keccak256("none")));
        statements.policyOf(keccak256("none"));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownPolicy.selector, keccak256("none")));
        statements.evaluate(unit, keccak256("none"));
    }

    function test_policy_refuses_malformed_input() public {
        T.PolicyInput memory p = _policyInput(T.MIX_PER_AXIS, T.CONFLICT_PRIORITY, false);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector); // no assessor
        statements.registerPolicy(p);

        p.assessors = new T.AssessorRule[](2);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        p.assessors[1] = T.AssessorRule(assessor, 7);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector); // the same assessor twice
        statements.registerPolicy(p);
        p.assessors[1] = T.AssessorRule(assessor2, 0);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        p.assessors[1] = T.AssessorRule(assessor2, 8);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        p.assessors[1] = T.AssessorRule(address(0), 7);
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        p.assessors[1] = T.AssessorRule(assessor2, 7);

        p.mixing = 3;
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        p.mixing = T.MIX_PER_AXIS;
        p.conflictRule = 3;
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        p.conflictRule = T.CONFLICT_PRIORITY;
        p.acceptedStates = 0;
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        // no policy accepts a retired unit
        p.acceptedStates = uint8(1 << uint8(T.OperatingState.Retired));
        vm.expectRevert(ACCFErrors.InvalidPolicy.selector);
        statements.registerPolicy(p);
        p.acceptedStates = STATE_ACTIVE_ONLY;
        p.profileId = keccak256("none");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownProfile.selector, keccak256("none")));
        statements.registerPolicy(p);
    }

    function test_receipt_binds_what_was_evaluated() public {
        _assessAll(assessor, unit);
        T.Evaluation memory e1 = _eval(unit);
        assertEq(e1.timepoint, T0);
        bytes32 other = _policy(assessor, T.MIX_PER_AXIS, T.CONFLICT_UNDETERMINED, false);
        assertTrue(statements.evaluate(unit, other).receipt != e1.receipt);
        vm.warp(T0 + 1);
        T.Evaluation memory e2 = _eval(unit);
        assertTrue(e2.receipt != e1.receipt);

        // at one timepoint, with the configuration unchanged, a new statement changes the receipt
        bytes32 before = _eval(unit).receipt;
        _issue(assessor, unit, T.AXIS_ECONOMIC, uint256(1) << 21, T.Result.NotSatisfied);
        T.Evaluation memory e3 = _eval(unit);
        assertTrue(e3.receipt != before);
        // and so does a revocation
        bytes32 id = statements.latestOf(unit, profileId, assessor, 0);
        vm.prank(assessor);
        statements.revoke(id, keccak256("withdrawn"));
        assertTrue(_eval(unit).receipt != e3.receipt);

        _upgrade(controller, unit, "alpha", T.SCH_INTERACTION, 2);
        assertTrue(_eval(unit).receipt != e3.receipt);
    }

    function test_interface_support() public view {
        assertTrue(statements.supportsInterface(type(IACCFStatements).interfaceId));
        assertTrue(statements.supportsInterface(0x01ffc9a7));
        assertTrue(statements.supportsInterface(0xda287a1d));
        assertFalse(statements.supportsInterface(0xffffffff));
        assertEq(statements.CLOCK_MODE(), "mode=timestamp");
    }

    function testFuzz_whole_is_satisfied_only_when_every_requirement_is(uint256 failing, uint256 missing) public {
        failing = failing & (INFRA | PROTO | ECON);
        missing = missing & (INFRA | PROTO | ECON) & ~failing;
        T.StatementInput[] memory batch = new T.StatementInput[](27);
        uint256 count;
        for (uint8 i = 0; i < 27; ++i) {
            uint256 bit = uint256(1) << i;
            if (missing & bit != 0) continue;
            (uint8 axis,) = profiles.baselineClass(i + 1);
            batch[count++] = _statement(unit, axis, bit, failing & bit != 0 ? T.Result.NotSatisfied : T.Result.Satisfied);
        }
        T.StatementInput[] memory trimmed = new T.StatementInput[](count);
        for (uint256 i = 0; i < count; ++i) {
            trimmed[i] = batch[i];
        }
        vm.prank(assessor);
        statements.issueBatch(trimmed);

        T.Evaluation memory e = _eval(unit);
        assertEq(e.open, failing | missing);
        assertEq(e.cellComplete, failing == 0 && missing == 0);
        uint256[3] memory masks = [INFRA, PROTO, ECON];
        bool anyFailed;
        bool anyOpen;
        for (uint256 axis = 0; axis < 3; ++axis) {
            T.Result expected = failing & masks[axis] != 0
                ? T.Result.NotSatisfied
                : missing & masks[axis] != 0 ? T.Result.Undetermined : T.Result.Satisfied;
            _assertResult(e.axes[axis], expected);
            anyFailed = anyFailed || expected == T.Result.NotSatisfied;
            anyOpen = anyOpen || expected == T.Result.Undetermined;
        }
        _assertResult(e.overall, anyFailed ? T.Result.NotSatisfied : anyOpen ? T.Result.Undetermined : T.Result.Satisfied);
    }

    function test_profile_can_require_dependencies_reached_through_relations() public {
        // a profile whose lineage-mechanism requirement also asks for the intelligence supply
        T.Requirement[] memory reqs = _baselineRequirements();
        uint256 model = uint256(1) << T.SEC_INTELLIGENCE;
        reqs[6].dependencies |= model;
        vm.prank(publisher);
        bytes32 strict = profiles.publish(keccak256("strict profile"), "ipfs://strict", true, bytes32(0), reqs);
        (, uint256 minimum) = profiles.baselineClass(7);
        T.StatementInput memory s = _statement(unit, T.AXIS_INFRASTRUCTURE, uint256(1) << 6, T.Result.Satisfied);
        s.profileId = strict;
        _depend(s, minimum);
        vm.prank(assessor);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DependencyOmitted.selector, minimum | model, minimum));
        statements.issue(s);
        // the scheme declares that it relies on the model: the same mask now reaches what the profile asks for
        T.TransitionInput memory input = _transitionInput(T.KIND_UPGRADE);
        input.relationEntries = new uint8[](1);
        input.relationMasks = new uint256[](1);
        input.relationEntries[0] = T.SCH_LINEAGE;
        input.relationMasks[0] = model;
        vm.prank(controller);
        units.transition(unit, input);
        _depend(s, minimum);
        vm.prank(assessor);
        statements.issue(s);
        assertEq(statements.latestOf(unit, strict, assessor, 6) != bytes32(0), true);
    }
}
