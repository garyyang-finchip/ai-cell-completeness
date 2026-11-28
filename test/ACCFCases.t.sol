// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-9999/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-9999/contracts/ACCFErrors.sol";
import {ACCFInteractionGate} from "../assets/erc-9999/contracts/examples/ACCFInteractionGate.sol";

/// @notice The three worked cases of the specification, end to end.
contract ACCFCasesTest is ACCFBase {
    // requirements whose Baseline minimum includes the boundary
    uint256 internal constant BOUNDARY_BOUND =
        (1 << 10) | (1 << 14) | (1 << 19) | (1 << 20) | (1 << 21) | (1 << 23) | (1 << 26);

    // ---------------------------------------------------------------------
    // Case A: assessment, upgrade, reassessment
    // ---------------------------------------------------------------------

    function test_caseA_assess_upgrade_reassess() public {
        bytes32 unit = _register(controller, "alpha");

        // registration states nothing about completeness
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.overall, T.Result.Undetermined);
        assertFalse(e.cellComplete);
        assertEq(e.open, INFRA | PROTO | ECON);

        _assessSplit(assessor, unit);
        e = _eval(unit);
        _assertResult(e.overall, T.Result.Satisfied);
        _assertResult(e.axes[0], T.Result.Satisfied);
        _assertResult(e.axes[1], T.Result.Satisfied);
        _assertResult(e.axes[2], T.Result.Satisfied);
        assertTrue(e.cellComplete);
        assertEq(e.open, 0);
        assertEq(e.flags, 0);

        // the unit replaces its model: one manifest section changes
        bytes32 rootBefore = units.unitOf(unit).manifestRoot;
        bytes32 modelStatement = statements.latestOf(unit, profileId, assessor, 1);
        bytes32 otherStatement = statements.latestOf(unit, profileId, assessor, 0);
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 2);

        e = _eval(unit);
        _assertResult(e.overall, T.Result.Undetermined);
        assertFalse(e.cellComplete);
        // exactly the requirements that depend on the model are open again
        assertEq(e.open, INFRA_MODEL | PROTO_MODEL | ECON_MODEL);
        assertEq(e.flags, T.FLAG_INAPPLICABLE);

        // the affected statement is kept as it was issued and no longer supports a current judgment
        T.Statement memory old = statements.statementOf(modelStatement);
        assertEq(old.manifestRoot, rootBefore);
        _assertResult(old.result, T.Result.Satisfied);
        (bool applicable, uint32 flags) = statements.applicability(modelStatement, false);
        assertFalse(applicable);
        assertEq(flags, T.FLAG_INAPPLICABLE);
        // the statement that does not depend on the model still does
        (applicable,) = statements.applicability(otherStatement, false);
        assertTrue(applicable);

        // only the affected requirements are assessed again
        _issue(assessor, unit, T.AXIS_INFRASTRUCTURE, INFRA_MODEL, T.Result.Satisfied);
        _issue(assessor, unit, T.AXIS_PROTOCOL, PROTO_MODEL, T.Result.Satisfied);
        e = _eval(unit);
        _assertResult(e.axes[0], T.Result.Satisfied);
        _assertResult(e.axes[1], T.Result.Satisfied);
        _assertResult(e.axes[2], T.Result.Undetermined);
        assertFalse(e.cellComplete);
        _issue(assessor, unit, T.AXIS_ECONOMIC, ECON_MODEL, T.Result.Satisfied);
        e = _eval(unit);
        assertTrue(e.cellComplete);
        assertEq(e.open, 0);

        assertEq(units.transitionCount(unit), 2);
        T.Transition memory t = units.transitionOf(units.transitionAt(unit, 1));
        assertEq(t.kind, T.KIND_UPGRADE);
        assertEq(t.changed, uint256(1) << T.SEC_INTELLIGENCE);
        assertEq(t.manifestVersion, 2);
    }

    function test_caseA_maintenance_window_and_return() public {
        bytes32 unit = _register(controller, "alpha");
        _assessAll(assessor, unit);
        assertTrue(_eval(unit).cellComplete);

        // maintenance: the results stand, the operating state is reported next to them
        _setState(controller, unit, T.KIND_SUSPENSION, T.OperatingState.Maintenance);
        T.Evaluation memory e = _eval(unit);
        _assertResult(e.overall, T.Result.Satisfied);
        assertFalse(e.stateAccepted);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_STATE);
        assertEq(uint8(e.state), uint8(T.OperatingState.Maintenance));

        // a repair restores the committed configuration and changes nothing in the manifest
        T.TransitionInput memory repair = _transitionInput(T.KIND_REPAIR);
        vm.prank(controller);
        units.transition(unit, repair);
        assertFalse(_eval(unit).cellComplete);

        _setState(controller, unit, T.KIND_RESUMPTION, T.OperatingState.Active);
        assertTrue(_eval(unit).cellComplete);
        assertEq(units.transitionCount(unit), 4);
    }

    // ---------------------------------------------------------------------
    // Case B: derivation and succession
    // ---------------------------------------------------------------------

    function test_caseB_derivation() public {
        bytes32 parent = _register(controller, "parent");
        vm.prank(controller);
        units.claimAccount(parent);
        _assessEach(assessor, parent);
        assertTrue(_eval(parent).cellComplete);

        // supported is not permitted: nothing can be derived before the authorization says so
        assertFalse(units.derivationPermitted(parent, 0));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationNotPermitted.selector, parent));
        vm.prank(controller);
        units.derive(parent, _unitInput("child-1"), T.DerivationTerms(0, new bytes32[](0)));

        vm.prank(controller);
        units.setDerivationAllowance(
            parent,
            T.DerivationAllowance({
                enabled: true,
                limits: T.LIMIT_COUNT | T.LIMIT_GENERATION | T.LIMIT_BUDGET,
                maxChildren: 2,
                maxGeneration: 1,
                budget: 100
            })
        );
        assertTrue(units.derivationPermitted(parent, 60));

        vm.warp(T0 + DAY);
        vm.prank(controller);
        (bytes32 child,) = units.derive(parent, _unitInput("child-1"), T.DerivationTerms(60, new bytes32[](0)));

        T.Unit memory c = units.unitOf(child);
        assertEq(c.parent, parent);
        assertEq(c.generation, 1);
        assertEq(c.bornAt, T0 + DAY);
        assertEq(c.controller, controller);

        // the child holds no conclusion of the parent
        T.Evaluation memory e = _eval(child);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.open, INFRA | PROTO | ECON);
        assertFalse(e.cellComplete);

        // what the parent granted left its boundary: with one statement per requirement, exactly the
        // conclusions bound to the boundary are open again
        e = _eval(parent);
        assertFalse(e.cellComplete);
        assertEq(e.open, BOUNDARY_BOUND);

        // the parent's account stays the parent's
        vm.expectRevert(
            abi.encodeWithSelector(ACCFErrors.AlreadyClaimed.selector, units.accountKey(controller), parent)
        );
        vm.prank(controller);
        units.claimAccount(child);

        // the child cannot be assessed on a period in which it did not exist
        T.StatementInput memory s = _statement(child, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        s.observedFrom = T0;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.WindowPrecedesUnit.selector, T0, T0 + DAY));
        vm.prank(assessor);
        statements.issue(s);

        // on its own record, later, it can
        vm.warp(T0 + 40 * DAY);
        _assessAll(assessor, child);
        assertTrue(_eval(child).cellComplete);
        assertGe(statements.statementOf(statements.latestOf(child, profileId, assessor, 20)).observedFrom, T0 + DAY);

        // the budget limit is on the sum over all children
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, parent, T.LIMIT_BUDGET));
        vm.prank(controller);
        units.derive(parent, _unitInput("child-2"), T.DerivationTerms(50, new bytes32[](0)));
        vm.prank(controller);
        units.derive(parent, _unitInput("child-2"), T.DerivationTerms(40, new bytes32[](0)));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, parent, T.LIMIT_COUNT));
        vm.prank(controller);
        units.derive(parent, _unitInput("child-3"), T.DerivationTerms(0, new bytes32[](0)));

        // the child cannot widen what it received
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AllowanceWidened.selector, T.LIMIT_BUDGET));
        vm.prank(controller);
        units.setDerivationAllowance(
            child, T.DerivationAllowance(true, T.LIMIT_GENERATION | T.LIMIT_BUDGET, 0, 1, 61)
        );
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AllowanceWidened.selector, T.LIMIT_GENERATION));
        vm.prank(controller);
        units.setDerivationAllowance(
            child, T.DerivationAllowance(true, T.LIMIT_GENERATION | T.LIMIT_BUDGET, 0, 2, 60)
        );
        vm.prank(controller);
        units.setDerivationAllowance(
            child, T.DerivationAllowance(true, T.LIMIT_GENERATION | T.LIMIT_BUDGET, 0, 1, 60)
        );
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, child, T.LIMIT_GENERATION));
        vm.prank(controller);
        units.derive(child, _unitInput("grandchild"), T.DerivationTerms(0, new bytes32[](0)));
    }

    function test_caseB_succession() public {
        address controller2 = makeAddr("controller2");
        bytes32 predecessor = _register(controller, "predecessor");
        bytes32 successor = _register(controller2, "successor");
        vm.prank(controller);
        units.claimAccount(predecessor);
        bytes32 capacity = keccak256("capacity entitlement 1");
        vm.prank(controller);
        units.claimResource(predecessor, capacity);
        _assessAll(assessor, predecessor);
        _assessAll(assessor, successor);
        assertTrue(_eval(successor).cellComplete);

        T.SuccessionTerms memory terms;
        terms.claims = new bytes32[](2);
        terms.claims[0] = units.accountKey(controller);
        terms.claims[1] = capacity;
        terms.retirePredecessor = true;
        terms.detailsHash = keccak256("succession record");
        terms.detailsURI = "ipfs://succession";
        terms.expiry = T0 + DAY;

        vm.prank(controller);
        bytes32 proposal = units.proposeSuccession(predecessor, successor, terms);

        // nothing passes without the successor's acceptance, and only on the terms offered
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, successor, controller));
        vm.prank(controller);
        units.acceptSuccession(proposal, terms, keccak256("successor descriptor 2"), "");
        T.SuccessionTerms memory other;
        other.claims = terms.claims;
        other.retirePredecessor = true;
        other.detailsHash = keccak256("other record");
        other.detailsURI = terms.detailsURI;
        other.expiry = terms.expiry;
        vm.expectRevert(ACCFErrors.TermsMismatch.selector);
        vm.prank(controller2);
        units.acceptSuccession(proposal, other, keccak256("successor descriptor 2"), "");

        vm.prank(controller2);
        units.acceptSuccession(proposal, terms, keccak256("successor descriptor 2"), "ipfs://descriptor-2");

        assertEq(uint8(units.unitOf(predecessor).state), uint8(T.OperatingState.Retired));
        assertEq(units.claimantOf(capacity), successor);
        assertTrue(units.isAccountOf(successor, controller));
        assertEq(units.unitOf(predecessor).claimCount, 0);
        assertEq(units.unitOf(successor).claimCount, 2);

        // the successor's boundary changed. Its statements each cover a whole axis, so the two statements
        // that depend on the boundary lapse whole; the infrastructure statement stands
        T.Evaluation memory e = _eval(successor);
        assertFalse(e.cellComplete);
        assertEq(e.open, PROTO | ECON);
        _assertResult(e.axes[0], T.Result.Satisfied);
        _issue(assessor, successor, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(assessor, successor, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        assertTrue(_eval(successor).cellComplete);

        // the predecessor is retired: its record stays, nothing new is stated about it
        e = _eval(predecessor);
        assertFalse(e.cellComplete);
        assertFalse(e.stateAccepted);
        T.StatementInput memory s = _statement(predecessor, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.Retired.selector, predecessor));
        vm.prank(assessor);
        statements.issue(s);

        T.Transition memory t = units.transitionOf(units.transitionAt(successor, units.transitionCount(successor) - 1));
        assertEq(t.kind, T.KIND_SUCCESSION);
        assertEq(t.counterpart, predecessor);
        assertEq(t.detailsHash, terms.detailsHash);
    }

    // ---------------------------------------------------------------------
    // Case C: composition, group registration and interaction
    // ---------------------------------------------------------------------

    address internal ctrlA = makeAddr("controller A");
    address internal ctrlB = makeAddr("controller B");
    address internal ctrlG = makeAddr("controller G");
    address internal agentA = makeAddr("agent A");
    address internal agentB = makeAddr("agent B");

    function _group() internal returns (bytes32 a, bytes32 b, bytes32 g) {
        a = _register(ctrlA, "member-a");
        b = _register(ctrlB, "member-b");
        g = _registerRanked(ctrlG, "group", 1);
        vm.prank(ctrlA);
        units.approveAccount(a, agentA, true);
        vm.prank(agentA);
        units.claimAccount(a);
        _assessAll(assessor, a);
        _assessAll(assessor, b);
    }

    function test_caseC_composition() public {
        (bytes32 a, bytes32 b, bytes32 g) = _group();

        // complete members do not make a complete group
        assertTrue(_eval(a).cellComplete);
        assertTrue(_eval(b).cellComplete);
        _assertResult(_eval(g).overall, T.Result.Undetermined);

        // A joins and takes on duties for the group: A declares itself affected
        vm.prank(ctrlG);
        bytes32 p1 = units.proposeMembership(g, a, true, false, keccak256("terms a"), "ipfs://terms-a", T0 + DAY);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, a, ctrlG));
        vm.prank(ctrlG);
        units.acceptMembership(p1, false);
        vm.prank(ctrlA);
        units.acceptMembership(p1, true);
        // B joins on terms that leave its own boundary as it is
        vm.prank(ctrlB);
        bytes32 p2 = units.proposeMembership(g, b, false, false, keccak256("terms b"), "ipfs://terms-b", T0 + DAY);
        vm.prank(ctrlG);
        units.acceptMembership(p2, true); // the group side cannot declare for the member

        assertTrue(units.isMember(g, a));
        assertTrue(units.isMember(g, b));
        assertEq(units.unitOf(g).memberCount, 2);
        assertEq(units.unitOf(g).boundaryVersion, 3);
        assertFalse(_eval(a).cellComplete);
        assertEq(_eval(a).open, PROTO | ECON);
        assertTrue(_eval(b).cellComplete);

        // the group cannot count a member's account as its own
        vm.prank(ctrlG);
        units.approveAccount(g, agentA, true);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyClaimed.selector, units.accountKey(agentA), a));
        vm.prank(agentA);
        units.claimAccount(g);
        vm.prank(ctrlG);
        units.claimAccount(g);

        // the group is assessed on its own boundary; it can be complete while a member is not
        _assessAll(assessor, g);
        assertTrue(_eval(g).cellComplete);
        assertFalse(_eval(a).cellComplete);

        // a member leaves: the group's boundary changed and its boundary-bound conclusions are open again
        vm.prank(ctrlA);
        units.endMembership(g, a, false, true, keccak256("exit a"), "ipfs://exit-a");
        T.Evaluation memory e = _eval(g);
        assertFalse(e.cellComplete);
        assertEq(e.open, PROTO | ECON);
        _issue(assessor, g, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(assessor, g, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
        assertTrue(_eval(g).cellComplete);

        // a unit with members or memberships cannot be retired: nothing owed may lose its bearer
        T.TransitionInput memory retire = _transitionInput(T.KIND_RETIREMENT);
        retire.state = T.OperatingState.Retired;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.OutstandingRelations.selector, g));
        vm.prank(ctrlG);
        units.transition(g, retire);
    }

    function test_caseC_recursive_composition() public {
        (bytes32 a,, bytes32 g) = _group();
        bytes32 federation = _registerRanked(ctrlG, "federation", 2);
        vm.prank(ctrlG);
        bytes32 p = units.proposeMembership(federation, g, true, false, keccak256("terms g"), "", T0 + DAY);
        vm.prank(ctrlG);
        units.acceptMembership(p, false);
        assertTrue(units.isMember(federation, g));
        // rank orders composition: a group never becomes a member of something at or below its own rank
        vm.expectRevert(ACCFErrors.InvalidRank.selector);
        vm.prank(ctrlG);
        units.proposeMembership(g, federation, true, false, keccak256("terms"), "", T0 + DAY);
        vm.expectRevert(ACCFErrors.InvalidRank.selector);
        vm.prank(ctrlA);
        units.proposeMembership(a, a, true, false, keccak256("terms"), "", T0 + DAY);
    }

    function test_caseC_interaction_with_refusal() public {
        (bytes32 a, bytes32 b,) = _group();
        ACCFInteractionGate gate = new ACCFInteractionGate(address(units), address(statements), policyId);
        bytes32 slot = keccak256("demand and work");
        bytes32 standard = keccak256("ERC-8414");
        uint256 scope = gate.SCOPE_INTERACT();

        vm.prank(ctrlA);
        gate.declareBinding(a, slot, standard, 1);
        vm.prank(ctrlB);
        gate.declareBinding(b, slot, standard, 1);
        vm.prank(ctrlA);
        units.setOperator(a, agentA, scope, T0 + 30 * DAY);

        // both sides use the same rule set, both are complete, A's agent is authorized: the offer stands
        vm.prank(agentA);
        (bytes32 id, ACCFInteractionGate.Refusal ground) = gate.offer(a, b, slot, keccak256("terms"));
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.None));
        assertTrue(id != bytes32(0));

        // B's agent holds no authorization on this path: refused on that ground, with a shared rule set
        (bool known, bool matches) = gate.compatible(a, b, slot);
        assertTrue(known && matches);
        vm.expectEmit(true, true, true, true);
        emit ACCFInteractionGate.Refused(a, b, slot, ACCFInteractionGate.Refusal.NotAuthorized, agentB);
        vm.prank(agentB);
        ground = gate.accept(id);
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.NotAuthorized));
        assertEq(uint8(gate.interactionOf(id).stage), uint8(ACCFInteractionGate.Stage.Offered));

        // once authorized, acceptance, delivery and receipt follow
        vm.prank(ctrlB);
        units.setOperator(b, agentB, scope, T0 + 30 * DAY);
        vm.prank(agentB);
        ground = gate.accept(id);
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.None));
        vm.prank(agentB);
        gate.deliver(id, keccak256("delivery"));
        vm.prank(agentA);
        gate.acknowledge(id, keccak256("receipt"));
        ACCFInteractionGate.Interaction memory x = gate.interactionOf(id);
        assertEq(uint8(x.stage), uint8(ACCFInteractionGate.Stage.Receipted));
        assertEq(x.receiptHash, keccak256("receipt"));

        // an authorization ends at its expiry
        vm.warp(T0 + 31 * DAY);
        vm.prank(agentA);
        (, ground) = gate.offer(a, b, slot, keccak256("terms 2"));
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.NotAuthorized));
    }

    function test_caseC_interaction_other_refusals() public {
        (bytes32 a, bytes32 b,) = _group();
        ACCFInteractionGate gate = new ACCFInteractionGate(address(units), address(statements), policyId);
        bytes32 slot = keccak256("demand and work");

        // no declared rule set
        vm.prank(ctrlA);
        (, ACCFInteractionGate.Refusal ground) = gate.offer(a, b, slot, keccak256("terms"));
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.UnknownBinding));

        // different versions of one rule set are not compatible by number alone
        vm.prank(ctrlA);
        gate.declareBinding(a, slot, keccak256("ERC-8414"), 1);
        vm.prank(ctrlB);
        gate.declareBinding(b, slot, keccak256("ERC-8414"), 2);
        vm.prank(ctrlA);
        (, ground) = gate.offer(a, b, slot, keccak256("terms"));
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.Incompatible));

        // a declared adaptation makes them compatible
        vm.prank(ctrlB);
        gate.declareAdaptation(b, slot, keccak256("ERC-8414"), 1, true);
        vm.prank(ctrlA);
        (bytes32 id, ACCFInteractionGate.Refusal ok) = gate.offer(a, b, slot, keccak256("terms"));
        assertEq(uint8(ok), uint8(ACCFInteractionGate.Refusal.None));
        assertTrue(id != bytes32(0));

        // a side that is not cell-complete under the gate's policy is refused on that ground
        _upgrade(ctrlB, b, "member-b", T.SEC_INTELLIGENCE, 2);
        vm.prank(ctrlA);
        (, ground) = gate.offer(a, b, slot, keccak256("terms"));
        assertEq(uint8(ground), uint8(ACCFInteractionGate.Refusal.NotComplete));
    }
}
