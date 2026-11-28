// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-9999/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-9999/contracts/ACCFErrors.sol";
import {IACCFUnits} from "../assets/erc-9999/contracts/interfaces/IACCFUnits.sol";

/// @notice Cell Records, manifest commitments, control, claims and single-unit transitions.
contract ACCFUnitsTest is ACCFBase {
    bytes32 internal unit;

    function setUp() public override {
        super.setUp();
        unit = _register(controller, "alpha");
    }

    // ---------------------------------------------------------------------
    // Registration and manifest
    // ---------------------------------------------------------------------

    function test_register_records_unit() public view {
        T.Unit memory u = units.unitOf(unit);
        assertEq(u.controller, controller);
        assertEq(u.subjectKey, keccak256(abi.encode(keccak256("example"), bytes("alpha"))));
        assertEq(u.subjectKey, units.subjectKeyOf(keccak256("example"), bytes("alpha")));
        assertEq(uint8(u.state), uint8(T.OperatingState.Active));
        assertEq(u.boundaryVersion, 1);
        assertEq(u.controlVersion, 1);
        assertEq(u.manifestVersion, 1);
        assertEq(u.entries, ENTRIES_ALL);
        assertEq(u.registeredAt, T0);
        assertEq(u.bornAt, 0);
        assertEq(u.parent, bytes32(0));
        assertTrue(units.exists(unit));
        assertFalse(units.exists(keccak256("none")));

        (uint8[] memory entries, bytes32[] memory hashes) = units.entriesOf(unit);
        assertEq(entries.length, 12);
        assertEq(u.manifestRoot, units.computeRoot(entries, hashes));
        assertEq(units.entryOf(unit, T.SEC_ECONOMIC), _entryHash("alpha", T.SEC_ECONOMIC, 1));

        assertEq(units.transitionCount(unit), 1);
        T.Transition memory t = units.transitionOf(units.transitionAt(unit, 0));
        assertEq(t.kind, T.KIND_REGISTRATION);
        assertEq(t.actor, controller);
        assertEq(t.changed, ENTRIES_ALL | T.DEP_BOUNDARY | T.DEP_CONTROL);
    }

    function test_register_refuses_incomplete_input() public {
        T.UnitInput memory input = _unitInput("beta");
        input.descriptorHash = bytes32(0);
        vm.expectRevert(ACCFErrors.DescriptorRequired.selector);
        units.register(input);

        input = _unitInput("beta");
        input.detailsHash = bytes32(0);
        vm.expectRevert(ACCFErrors.DetailsRequired.selector);
        units.register(input);

        input = _unitInput("beta");
        input.state = T.OperatingState.None;
        vm.expectRevert(ACCFErrors.InvalidState.selector);
        units.register(input);
        input.state = T.OperatingState.Retired;
        vm.expectRevert(ACCFErrors.InvalidState.selector);
        units.register(input);
    }

    function test_register_refuses_malformed_entries() public {
        T.UnitInput memory input = _unitInput("beta");
        input.entries[3] = 2; // not ascending
        vm.expectRevert(ACCFErrors.InvalidEntries.selector);
        units.register(input);

        input = _unitInput("beta");
        input.entries[11] = 240; // past the last entry
        vm.expectRevert(ACCFErrors.InvalidEntries.selector);
        units.register(input);

        input = _unitInput("beta");
        input.entryHashes = new bytes32[](11);
        vm.expectRevert(ACCFErrors.InvalidEntries.selector);
        units.register(input);
    }

    function test_register_with_partial_manifest_and_extension_entry() public {
        T.UnitInput memory input = _unitInput("beta");
        input.entries = new uint8[](3);
        input.entryHashes = new bytes32[](3);
        input.entries[0] = T.SEC_EXECUTION;
        input.entries[1] = T.SEC_CONTROL;
        input.entries[2] = 40; // extension entry
        for (uint256 i = 0; i < 3; ++i) {
            input.entryHashes[i] = keccak256(abi.encode("beta", i));
        }
        bytes32 beta = units.register(input);
        assertEq(units.unitOf(beta).entries, (1 << 0) | (1 << 7) | (uint256(1) << 40));
        (uint8[] memory entries,) = units.entriesOf(beta);
        assertEq(entries.length, 3);
        assertEq(entries[2], 40);
    }

    function test_entry_removed_by_zero_commitment() public {
        T.TransitionInput memory input = _transitionInput(T.KIND_UPGRADE);
        input.entries = new uint8[](1);
        input.entryHashes = new bytes32[](1);
        input.entries[0] = T.SCH_COMPOSITION;
        vm.prank(controller);
        units.transition(unit, input);
        assertEq(units.unitOf(unit).entries, ENTRIES_ALL & ~(uint256(1) << T.SCH_COMPOSITION));
        (uint8[] memory entries, bytes32[] memory hashes) = units.entriesOf(unit);
        assertEq(entries.length, 11);
        assertEq(units.unitOf(unit).manifestRoot, units.computeRoot(entries, hashes));
    }

    function test_computeRoot_refuses_malformed_input() public {
        uint8[] memory entries = new uint8[](2);
        bytes32[] memory hashes = new bytes32[](2);
        entries[0] = 1;
        entries[1] = 1;
        hashes[0] = keccak256("a");
        hashes[1] = keccak256("b");
        vm.expectRevert(ACCFErrors.InvalidEntries.selector);
        units.computeRoot(entries, hashes);
        entries[1] = 2;
        hashes[1] = bytes32(0);
        vm.expectRevert(ACCFErrors.InvalidEntries.selector);
        units.computeRoot(entries, hashes);
    }

    // ---------------------------------------------------------------------
    // Dependency digests
    // ---------------------------------------------------------------------

    function test_digest_follows_only_what_the_mask_names() public {
        uint256 mask = (1 << T.SEC_EXECUTION) | (1 << T.SEC_ECONOMIC);
        bytes32 before = units.dependencyDigest(unit, mask);
        _upgrade(controller, unit, "alpha", T.SEC_INTELLIGENCE, 2);
        assertEq(units.dependencyDigest(unit, mask), before);
        _upgrade(controller, unit, "alpha", T.SEC_ECONOMIC, 2);
        assertTrue(units.dependencyDigest(unit, mask) != before);
        // restoring the committed value restores the digest
        _upgrade(controller, unit, "alpha", T.SEC_ECONOMIC, 1);
        assertEq(units.dependencyDigest(unit, mask), before);
    }

    function test_digest_follows_boundary_and_control() public {
        uint256 entry = uint256(1) << T.SEC_PROTOCOL;
        bytes32 plain = units.dependencyDigest(unit, entry);
        bytes32 bounded = units.dependencyDigest(unit, entry | T.DEP_BOUNDARY);
        bytes32 controlled = units.dependencyDigest(unit, entry | T.DEP_CONTROL);

        T.TransitionInput memory input = _transitionInput(T.KIND_BOUNDARY_CHANGE);
        input.descriptorHash = keccak256("descriptor 2");
        vm.prank(controller);
        units.transition(unit, input);
        assertEq(units.dependencyDigest(unit, entry), plain);
        assertEq(units.dependencyDigest(unit, entry | T.DEP_CONTROL), controlled);
        assertTrue(units.dependencyDigest(unit, entry | T.DEP_BOUNDARY) != bounded);

        vm.prank(controller);
        units.proposeControl(unit, stranger, keccak256("handover"), "", T0 + DAY);
        vm.prank(stranger);
        units.acceptControl(unit, bytes32(0), "");
        assertEq(units.dependencyDigest(unit, entry), plain);
        assertTrue(units.dependencyDigest(unit, entry | T.DEP_CONTROL) != controlled);
    }

    function test_digest_refuses_reserved_bits() public {
        vm.expectRevert(ACCFErrors.InvalidEntries.selector);
        units.dependencyDigest(unit, uint256(1) << 245);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownUnit.selector, keccak256("none")));
        units.dependencyDigest(keccak256("none"), 1);
    }

    function testFuzz_digest_independent_of_other_entries(uint8 changed, uint256 mask) public {
        changed = uint8(bound(changed, 0, 11));
        mask = mask & ENTRIES_ALL;
        bytes32 before = units.dependencyDigest(unit, mask);
        _upgrade(controller, unit, "alpha", changed, 2);
        bool named = (mask >> changed) & 1 == 1;
        assertEq(units.dependencyDigest(unit, mask) != before, named);
    }

    // ---------------------------------------------------------------------
    // Transition rules
    // ---------------------------------------------------------------------

    function test_transition_requires_details() public {
        T.TransitionInput memory input = _transitionInput(T.KIND_REPAIR);
        input.detailsHash = bytes32(0);
        vm.expectRevert(ACCFErrors.DetailsRequired.selector);
        vm.prank(controller);
        units.transition(unit, input);
    }

    function test_transition_kind_rules() public {
        T.TransitionInput memory input = _transitionInput(T.KIND_UPGRADE);
        vm.expectRevert(ACCFErrors.NothingChanged.selector);
        vm.prank(controller);
        units.transition(unit, input);

        // an upgrade to the value already committed changes nothing
        input.entries = new uint8[](1);
        input.entryHashes = new bytes32[](1);
        input.entries[0] = T.SEC_STATE;
        input.entryHashes[0] = _entryHash("alpha", T.SEC_STATE, 1);
        vm.expectRevert(ACCFErrors.NothingChanged.selector);
        vm.prank(controller);
        units.transition(unit, input);

        // a migration changes the execution section
        input.kind = T.KIND_MIGRATION;
        input.entryHashes[0] = _entryHash("alpha", T.SEC_STATE, 2);
        vm.expectRevert(ACCFErrors.NothingChanged.selector);
        vm.prank(controller);
        units.transition(unit, input);
        input.entries[0] = T.SEC_EXECUTION;
        input.entryHashes[0] = _entryHash("alpha", T.SEC_EXECUTION, 2);
        vm.prank(controller);
        units.transition(unit, input);
        assertEq(units.unitOf(unit).manifestVersion, 2);

        // a repair, a suspension and a boundary change do not touch the manifest
        input.kind = T.KIND_REPAIR;
        input.entryHashes[0] = _entryHash("alpha", T.SEC_EXECUTION, 3);
        vm.expectRevert(ACCFErrors.UnexpectedChange.selector);
        vm.prank(controller);
        units.transition(unit, input);
        input.kind = T.KIND_BOUNDARY_CHANGE;
        input.descriptorHash = keccak256("descriptor 2");
        vm.expectRevert(ACCFErrors.UnexpectedChange.selector);
        vm.prank(controller);
        units.transition(unit, input);

        T.TransitionInput memory boundary = _transitionInput(T.KIND_BOUNDARY_CHANGE);
        vm.expectRevert(ACCFErrors.DescriptorRequired.selector);
        vm.prank(controller);
        units.transition(unit, boundary);
    }

    function test_transition_refuses_kinds_with_their_own_functions() public {
        uint8[6] memory kinds = [
            T.KIND_REGISTRATION,
            T.KIND_DERIVATION,
            T.KIND_SUCCESSION,
            T.KIND_COMPOSITION,
            T.KIND_DECOMPOSITION,
            T.KIND_CONTROL_CHANGE
        ];
        for (uint256 i = 0; i < kinds.length; ++i) {
            T.TransitionInput memory input = _transitionInput(kinds[i]);
            vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidKind.selector, kinds[i]));
            vm.prank(controller);
            units.transition(unit, input);
        }
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidKind.selector, uint8(13)));
        vm.prank(controller);
        units.transition(unit, _transitionInput(13));
    }

    function test_state_rules() public {
        // suspension names a non-active state; resumption returns from one
        T.TransitionInput memory input = _transitionInput(T.KIND_SUSPENSION);
        input.state = T.OperatingState.Active;
        vm.expectRevert(ACCFErrors.InvalidState.selector);
        vm.prank(controller);
        units.transition(unit, input);
        input = _transitionInput(T.KIND_RESUMPTION);
        input.state = T.OperatingState.Active;
        vm.expectRevert(ACCFErrors.InvalidState.selector);
        vm.prank(controller);
        units.transition(unit, input);

        _setState(controller, unit, T.KIND_SUSPENSION, T.OperatingState.Suspended);
        assertEq(uint8(units.unitOf(unit).state), uint8(T.OperatingState.Suspended));
        _setState(controller, unit, T.KIND_RESUMPTION, T.OperatingState.Degraded);
        assertEq(uint8(units.unitOf(unit).state), uint8(T.OperatingState.Degraded));

        // only a retirement retires
        input = _transitionInput(T.KIND_UPGRADE);
        input.entries = new uint8[](1);
        input.entryHashes = new bytes32[](1);
        input.entries[0] = T.SEC_STATE;
        input.entryHashes[0] = keccak256("state 2");
        input.state = T.OperatingState.Retired;
        vm.expectRevert(ACCFErrors.InvalidState.selector);
        vm.prank(controller);
        units.transition(unit, input);

        // an upgrade may name the state it leaves the unit in
        input.state = T.OperatingState.Maintenance;
        vm.prank(controller);
        units.transition(unit, input);
        assertEq(uint8(units.unitOf(unit).state), uint8(T.OperatingState.Maintenance));
    }

    function test_retirement_is_terminal() public {
        _setState(controller, unit, T.KIND_RETIREMENT, T.OperatingState.Retired);
        assertEq(uint8(units.unitOf(unit).state), uint8(T.OperatingState.Retired));
        assertFalse(units.isAuthorized(unit, controller, T.SCOPE_MANIFEST));
        T.TransitionInput memory input = _transitionInput(T.KIND_RESUMPTION);
        input.state = T.OperatingState.Active;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.Retired.selector, unit));
        vm.prank(controller);
        units.transition(unit, input);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.Retired.selector, unit));
        vm.prank(controller);
        units.claimAccount(unit);
    }

    function test_retirement_requires_claims_released() public {
        vm.prank(controller);
        units.claimAccount(unit);
        T.TransitionInput memory input = _transitionInput(T.KIND_RETIREMENT);
        input.state = T.OperatingState.Retired;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.OutstandingRelations.selector, unit));
        vm.prank(controller);
        units.transition(unit, input);
        bytes32 key = units.accountKey(controller);
        vm.prank(controller);
        units.release(unit, key);
        vm.prank(controller);
        units.transition(unit, input);
    }

    function test_extension_kind_is_recorded() public {
        T.TransitionInput memory input = _transitionInput(200);
        input.descriptorHash = keccak256("descriptor 2");
        vm.prank(controller);
        bytes32 id = units.transition(unit, input);
        T.Transition memory t = units.transitionOf(id);
        assertEq(t.kind, 200);
        assertEq(t.changed, T.DEP_BOUNDARY);
        assertEq(t.boundaryVersion, 2);
    }

    // ---------------------------------------------------------------------
    // Authorization
    // ---------------------------------------------------------------------

    function test_stranger_cannot_act() public {
        T.TransitionInput memory input = _transitionInput(T.KIND_REPAIR);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.transition(unit, input);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.setOperator(unit, stranger, T.SCOPE_MANIFEST, T0 + DAY);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, 0, 0, 0, 0));
    }

    function test_operator_is_bounded_by_scope_and_time() public {
        address guardian = makeAddr("guardian");
        vm.prank(controller);
        units.setOperator(unit, guardian, T.SCOPE_STATE, T0 + 10 * DAY);
        (uint256 scopes, uint48 validUntil) = units.operatorOf(unit, guardian);
        assertEq(scopes, T.SCOPE_STATE);
        assertEq(validUntil, T0 + 10 * DAY);
        assertTrue(units.isAuthorized(unit, guardian, T.SCOPE_STATE));
        assertFalse(units.isAuthorized(unit, guardian, T.SCOPE_MANIFEST));
        assertFalse(units.isAuthorized(unit, guardian, T.SCOPE_STATE | T.SCOPE_MANIFEST));
        assertFalse(units.isAuthorized(unit, guardian, 0));

        // the guardian can stop the unit and cannot change it
        _setState(guardian, unit, T.KIND_SUSPENSION, T.OperatingState.Suspended);
        T.TransitionInput memory input = _transitionInput(T.KIND_REPAIR);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, guardian));
        vm.prank(guardian);
        units.transition(unit, input);
        // retirement and extension kinds are the controller's alone
        input = _transitionInput(T.KIND_RETIREMENT);
        input.state = T.OperatingState.Retired;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, guardian));
        vm.prank(guardian);
        units.transition(unit, input);

        vm.warp(T0 + 10 * DAY + 1);
        assertFalse(units.isAuthorized(unit, guardian, T.SCOPE_STATE));
        input = _transitionInput(T.KIND_RESUMPTION);
        input.state = T.OperatingState.Active;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, guardian));
        vm.prank(guardian);
        units.transition(unit, input);
    }

    function test_control_change_is_two_step_and_ends_grants() public {
        address next = makeAddr("next controller");
        address operator = makeAddr("operator");
        vm.prank(controller);
        units.setOperator(unit, operator, T.SCOPE_MANIFEST, T0 + 100 * DAY);

        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.proposeControl(unit, stranger, keccak256("takeover"), "", T0 + DAY);

        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "ipfs://handover", T0 + DAY);
        (address pending, uint48 expiry) = units.pendingControlOf(unit);
        assertEq(pending, next);
        assertEq(expiry, T0 + DAY);
        // a proposal changes nothing until the proposed controller accepts
        assertEq(units.unitOf(unit).controller, controller);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.acceptControl(unit, bytes32(0), "");

        vm.prank(next);
        bytes32 id = units.acceptControl(unit, bytes32(0), "");
        T.Unit memory u = units.unitOf(unit);
        assertEq(u.controller, next);
        assertEq(u.controlVersion, 2);
        assertEq(u.boundaryVersion, 1);
        T.Transition memory t = units.transitionOf(id);
        assertEq(t.kind, T.KIND_CONTROL_CHANGE);
        assertEq(t.changed, T.DEP_CONTROL);
        assertEq(t.detailsHash, keccak256("handover"));

        // grants of the previous control relation ended with it
        assertFalse(units.isAuthorized(unit, operator, T.SCOPE_MANIFEST));
        (uint256 scopes,) = units.operatorOf(unit, operator);
        assertEq(scopes, 0);
        assertFalse(units.isAuthorized(unit, controller, T.SCOPE_MANIFEST));
        assertTrue(units.isAuthorized(unit, next, T.SCOPE_MANIFEST));
    }

    function test_control_change_can_move_the_boundary() public {
        address next = makeAddr("next controller");
        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "", T0 + DAY);
        vm.prank(next);
        bytes32 id = units.acceptControl(unit, keccak256("descriptor 2"), "ipfs://descriptor-2");
        assertEq(units.unitOf(unit).boundaryVersion, 2);
        assertEq(units.transitionOf(id).changed, T.DEP_CONTROL | T.DEP_BOUNDARY);
    }

    function test_control_proposal_expires_and_can_be_cancelled() public {
        address next = makeAddr("next controller");
        vm.expectRevert(ACCFErrors.InvalidExpiry.selector);
        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "", T0);
        vm.expectRevert(ACCFErrors.InvalidAddress.selector);
        vm.prank(controller);
        units.proposeControl(unit, address(0), keccak256("handover"), "", T0 + DAY);
        vm.expectRevert(ACCFErrors.DetailsRequired.selector);
        vm.prank(controller);
        units.proposeControl(unit, next, bytes32(0), "", T0 + DAY);

        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "", T0 + DAY);
        vm.warp(T0 + DAY + 1);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, next));
        vm.prank(next);
        units.acceptControl(unit, bytes32(0), "");

        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "", T0 + 3 * DAY);
        vm.prank(controller);
        units.cancelControl(unit);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, next));
        vm.prank(next);
        units.acceptControl(unit, bytes32(0), "");
    }

    function test_recovery_rule() public {
        address recovery = makeAddr("recovery");
        address next = makeAddr("next controller");
        // without a recovery rule, only the controller proposes
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, recovery));
        vm.prank(recovery);
        units.proposeControl(unit, next, keccak256("recovery"), "", T0 + DAY);

        vm.prank(controller);
        units.setRecovery(unit, recovery);
        vm.prank(recovery);
        units.proposeControl(unit, next, keccak256("recovery"), "", T0 + DAY);
        // the controller withdraws the rule, and the proposal made under it falls
        vm.prank(controller);
        units.setRecovery(unit, address(0));
        (address pending,) = units.pendingControlOf(unit);
        assertEq(pending, address(0));

        vm.prank(controller);
        units.setRecovery(unit, recovery);
        vm.prank(recovery);
        units.proposeControl(unit, next, keccak256("recovery"), "", T0 + DAY);
        vm.prank(next);
        units.acceptControl(unit, bytes32(0), "");
        assertEq(units.unitOf(unit).controller, next);
        assertEq(units.unitOf(unit).recovery, recovery);
    }

    // ---------------------------------------------------------------------
    // Exclusive claims
    // ---------------------------------------------------------------------

    function test_account_claim_needs_both_sides() public {
        address account = makeAddr("account");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AccountNotApproved.selector, unit, account));
        vm.prank(account);
        units.claimAccount(unit);

        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, account));
        vm.prank(account);
        units.approveAccount(unit, account, true);

        vm.prank(controller);
        units.approveAccount(unit, account, true);
        vm.prank(account);
        units.claimAccount(unit);
        assertTrue(units.isAccountOf(unit, account));
        assertEq(units.claimantOf(units.accountKey(account)), unit);
        assertEq(units.unitOf(unit).claimCount, 1);
        // what is inside the boundary changed
        assertEq(units.unitOf(unit).boundaryVersion, 2);

        // an account is inside one boundary at most
        bytes32 other = _register(stranger, "other");
        vm.prank(stranger);
        units.approveAccount(other, account, true);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyClaimed.selector, units.accountKey(account), unit));
        vm.prank(account);
        units.claimAccount(other);

        // the account can leave by itself
        bytes32 accountKey = units.accountKey(account);
        vm.prank(account);
        units.release(unit, accountKey);
        assertFalse(units.isAccountOf(unit, account));
        assertEq(units.unitOf(unit).boundaryVersion, 3);
        vm.prank(account);
        units.claimAccount(other);
        assertTrue(units.isAccountOf(other, account));
    }

    function test_resource_claims() public {
        bytes32 key = keccak256("capacity entitlement");
        // keys in the account range are claimed by the account itself only
        bytes32 strangerKey = units.accountKey(stranger);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidClaimKey.selector, strangerKey));
        vm.prank(controller);
        units.claimResource(unit, strangerKey);

        vm.prank(controller);
        units.claimResource(unit, key);
        assertEq(units.claimantOf(key), unit);
        bytes32 other = _register(stranger, "other");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyClaimed.selector, key, unit));
        vm.prank(stranger);
        units.claimResource(other, key);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotClaimed.selector, key, other));
        vm.prank(stranger);
        units.release(other, key);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.release(unit, key);
        vm.prank(controller);
        units.release(unit, key);
        assertEq(units.claimantOf(key), bytes32(0));
    }

    function test_derivation_moves_claims_and_never_copies_them() public {
        bytes32 key = keccak256("capacity entitlement");
        vm.prank(controller);
        units.claimResource(unit, key);
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, 0, 0, 0, 0));
        bytes32[] memory claims = new bytes32[](1);
        claims[0] = key;
        vm.prank(controller);
        (bytes32 child,) = units.derive(unit, _unitInput("child"), T.DerivationTerms(0, claims));
        assertEq(units.claimantOf(key), child);
        assertEq(units.unitOf(unit).claimCount, 0);
        assertEq(units.unitOf(child).claimCount, 1);

        // it cannot be granted twice
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotClaimed.selector, key, unit));
        vm.prank(controller);
        units.derive(unit, _unitInput("child-2"), T.DerivationTerms(0, claims));
        // without a declared budget limit no budget is granted
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, unit, T.LIMIT_BUDGET));
        vm.prank(controller);
        units.derive(unit, _unitInput("child-2"), T.DerivationTerms(1, new bytes32[](0)));
    }

    function test_derivation_by_scoped_operator() public {
        address agent = makeAddr("agent");
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, T.LIMIT_COUNT, 1, 0, 0));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, agent));
        vm.prank(agent);
        units.derive(unit, _unitInput("child"), T.DerivationTerms(0, new bytes32[](0)));
        vm.prank(controller);
        units.setOperator(unit, agent, T.SCOPE_DERIVE, T0 + DAY);
        vm.prank(agent);
        (bytes32 child,) = units.derive(unit, _unitInput("child"), T.DerivationTerms(0, new bytes32[](0)));
        // the deriving account controls the child until control is handed over
        assertEq(units.unitOf(child).controller, agent);
        assertEq(units.derivationOf(unit).children, 1);
        assertFalse(units.derivationPermitted(unit, 0));
    }

    function test_derivation_refused_while_not_operating() public {
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, 0, 0, 0, 0));
        _setState(controller, unit, T.KIND_SUSPENSION, T.OperatingState.Suspended);
        assertFalse(units.derivationPermitted(unit, 0));
        vm.expectRevert(ACCFErrors.InvalidState.selector);
        vm.prank(controller);
        units.derive(unit, _unitInput("child"), T.DerivationTerms(0, new bytes32[](0)));
    }

    function test_allowance_cannot_fall_below_what_was_used() public {
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, T.LIMIT_COUNT | T.LIMIT_BUDGET, 3, 0, 100));
        vm.prank(controller);
        units.derive(unit, _unitInput("child"), T.DerivationTerms(70, new bytes32[](0)));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, unit, T.LIMIT_BUDGET));
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, T.LIMIT_BUDGET, 0, 0, 69));
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.DerivationLimit.selector, unit, T.LIMIT_COUNT));
        vm.prank(controller);
        units.setDerivationAllowance(unit, T.DerivationAllowance(true, T.LIMIT_COUNT, 0, 0, 0));
    }

    // ---------------------------------------------------------------------
    // Proposals
    // ---------------------------------------------------------------------

    function test_succession_predecessor_may_continue() public {
        bytes32 successor = _register(stranger, "successor");
        T.SuccessionTerms memory terms;
        terms.detailsHash = keccak256("partial succession");
        terms.expiry = T0 + DAY;
        // a predecessor that continues states its new boundary
        vm.expectRevert(ACCFErrors.DescriptorRequired.selector);
        vm.prank(controller);
        units.proposeSuccession(unit, successor, terms);
        terms.predecessorDescriptorHash = keccak256("predecessor descriptor 2");
        vm.expectRevert(ACCFErrors.SameUnit.selector);
        vm.prank(controller);
        units.proposeSuccession(unit, unit, terms);

        vm.prank(controller);
        bytes32 proposal = units.proposeSuccession(unit, successor, terms);
        vm.expectRevert(ACCFErrors.DescriptorRequired.selector);
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, bytes32(0), "");
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, keccak256("successor descriptor 2"), "");
        assertEq(uint8(units.unitOf(unit).state), uint8(T.OperatingState.Active));
        assertEq(units.unitOf(unit).boundaryVersion, 2);
        assertEq(units.unitOf(unit).descriptorHash, keccak256("predecessor descriptor 2"));
        assertEq(units.unitOf(successor).boundaryVersion, 2);
        // a proposal is used once
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.ProposalNotOpen.selector, proposal));
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, keccak256("successor descriptor 3"), "");
    }

    function test_proposals_expire_cancel_and_fall_with_control() public {
        bytes32 successor = _register(stranger, "successor");
        T.SuccessionTerms memory terms;
        terms.retirePredecessor = true;
        terms.detailsHash = keccak256("succession");
        terms.expiry = T0 + DAY;

        vm.prank(controller);
        bytes32 proposal = units.proposeSuccession(unit, successor, terms);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, unit, stranger));
        vm.prank(stranger);
        units.cancelProposal(proposal);
        vm.prank(controller);
        units.cancelProposal(proposal);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.ProposalNotOpen.selector, proposal));
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, keccak256("d"), "");

        vm.prank(controller);
        proposal = units.proposeSuccession(unit, successor, terms);
        vm.warp(T0 + DAY + 1);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.ProposalNotOpen.selector, proposal));
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, keccak256("d"), "");

        // an offer made under one control relation does not bind the next
        terms.expiry = T0 + 10 * DAY;
        vm.prank(controller);
        proposal = units.proposeSuccession(unit, successor, terms);
        address next = makeAddr("next controller");
        vm.prank(controller);
        units.proposeControl(unit, next, keccak256("handover"), "", T0 + 5 * DAY);
        vm.prank(next);
        units.acceptControl(unit, bytes32(0), "");
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.ProposalNotOpen.selector, proposal));
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, keccak256("d"), "");
    }

    function test_succession_cannot_retire_a_predecessor_with_relations() public {
        bytes32 successor = _register(stranger, "successor");
        vm.prank(controller);
        units.claimAccount(unit);
        T.SuccessionTerms memory terms;
        terms.retirePredecessor = true;
        terms.detailsHash = keccak256("succession");
        terms.expiry = T0 + DAY;
        vm.prank(controller);
        bytes32 proposal = units.proposeSuccession(unit, successor, terms);
        // the predecessor's account is not among the things handed over
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.OutstandingRelations.selector, unit));
        vm.prank(stranger);
        units.acceptSuccession(proposal, terms, keccak256("d"), "");
    }

    function test_membership_rules() public {
        bytes32 group = _registerRanked(stranger, "group", 1);
        vm.expectRevert(ACCFErrors.DetailsRequired.selector);
        vm.prank(stranger);
        units.proposeMembership(group, unit, true, false, bytes32(0), "", T0 + DAY);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotAuthorized.selector, group, controller));
        vm.prank(controller);
        units.proposeMembership(group, unit, true, false, keccak256("terms"), "", T0 + DAY);

        vm.prank(controller);
        bytes32 proposal = units.proposeMembership(group, unit, false, true, keccak256("terms"), "", T0 + DAY);
        vm.prank(stranger);
        units.acceptMembership(proposal, false);
        // the member side's declaration at the proposal stands
        assertEq(units.unitOf(unit).boundaryVersion, 2);
        assertEq(units.unitOf(unit).groupCount, 1);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.AlreadyMember.selector, group, unit));
        vm.prank(stranger);
        units.proposeMembership(group, unit, true, false, keccak256("terms"), "", T0 + DAY);

        // the group ends the membership; it cannot declare for the member
        vm.prank(stranger);
        units.endMembership(group, unit, true, true, keccak256("removal"), "");
        assertEq(units.unitOf(unit).boundaryVersion, 2);
        assertEq(units.unitOf(unit).groupCount, 0);
        assertEq(units.unitOf(group).memberCount, 0);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotMember.selector, group, unit));
        vm.prank(stranger);
        units.endMembership(group, unit, true, false, keccak256("removal"), "");
    }

    function test_interface_support() public view {
        assertTrue(units.supportsInterface(type(IACCFUnits).interfaceId));
        assertTrue(units.supportsInterface(0x01ffc9a7));
        assertTrue(units.supportsInterface(0xda287a1d));
        assertFalse(units.supportsInterface(0xffffffff));
        assertEq(units.clock(), uint48(block.timestamp));
        assertEq(units.CLOCK_MODE(), "mode=timestamp");
    }
}
