// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {ACCFTypes as T} from "../assets/erc-8523/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-8523/contracts/ACCFErrors.sol";
import {ACCFUnitRegistry} from "../assets/erc-8523/contracts/ACCFUnitRegistry.sol";
import {ACCFProfileRegistry} from "../assets/erc-8523/contracts/ACCFProfileRegistry.sol";
import {ACCFStatementRegistry} from "../assets/erc-8523/contracts/ACCFStatementRegistry.sol";

/// @notice Shared fixture: the three registries, a Baseline profile with one requirement per Baseline class
///         (requirement index = class - 1), and a consumer policy that accepts one assessor for all axes.
abstract contract ACCFBase is Test {
    ACCFUnitRegistry internal units;
    ACCFProfileRegistry internal profiles;
    ACCFStatementRegistry internal statements;

    address internal publisher = makeAddr("publisher");
    address internal controller = makeAddr("controller");
    address internal assessor = makeAddr("assessor");
    address internal assessor2 = makeAddr("assessor2");
    address internal consumer = makeAddr("consumer");
    address internal stranger = makeAddr("stranger");

    bytes32 internal profileId;
    bytes32 internal policyId;

    uint48 internal constant T0 = 1_800_000_000;
    uint48 internal constant DAY = 86_400;

    uint256 internal constant ENTRIES_ALL = 0xfff; // sections 0..7 and schemes 8..11
    uint256 internal constant INFRA = 0x3ff; // requirements 0..9
    uint256 internal constant PROTO = uint256(0x1ff) << 10; // requirements 10..18
    uint256 internal constant ECON = uint256(0xff) << 19; // requirements 19..26
    // requirements whose Baseline minimum includes the intelligence supply section
    uint256 internal constant INFRA_MODEL = (1 << 1) | (1 << 3);
    uint256 internal constant PROTO_MODEL = 1 << 13;
    uint256 internal constant ECON_MODEL = (1 << 20) | (1 << 22);

    bytes32 internal constant METHOD = keccak256("example assessment method, version 1");
    uint8 internal constant STATE_ACTIVE_ONLY = uint8(1) << uint8(T.OperatingState.Active);

    function setUp() public virtual {
        vm.warp(T0);
        units = new ACCFUnitRegistry();
        profiles = new ACCFProfileRegistry();
        statements = new ACCFStatementRegistry(address(units), address(profiles));
        T.Requirement[] memory reqs = _baselineRequirements();
        vm.prank(publisher);
        profileId = profiles.publish(keccak256("baseline profile"), "ipfs://profile", true, bytes32(0), reqs);
        policyId = _policy(assessor, T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
    }

    // ---------------------------------------------------------------------
    // Profiles and policies
    // ---------------------------------------------------------------------

    function _baselineRequirements() internal view returns (T.Requirement[] memory reqs) {
        uint8 count = profiles.baselineClassCount();
        reqs = new T.Requirement[](count);
        for (uint8 c = 1; c <= count; ++c) {
            (uint8 axis, uint256 dependencies) = profiles.baselineClass(c);
            reqs[c - 1] = T.Requirement({axis: axis, baselineClass: c, conditional: false, dependencies: dependencies});
        }
    }

    function _policyInput(uint8 mixing, uint8 conflictRule, bool live) internal view returns (T.PolicyInput memory p) {
        p.profileId = profileId;
        p.mixing = mixing;
        p.conflictRule = conflictRule;
        p.acceptedStates = STATE_ACTIVE_ONLY;
        p.liveEvidence = live;
        p.contentHash = keccak256("policy");
        p.uri = "ipfs://policy";
    }

    function _policy(address a, uint8 mixing, uint8 conflictRule, bool live) internal returns (bytes32) {
        T.PolicyInput memory p = _policyInput(mixing, conflictRule, live);
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(a, 7);
        vm.prank(consumer);
        return statements.registerPolicy(p);
    }

    function _policy2(address a, uint8 axesA, address b, uint8 axesB, uint8 mixing, uint8 conflictRule)
        internal
        returns (bytes32)
    {
        T.PolicyInput memory p = _policyInput(mixing, conflictRule, false);
        p.assessors = new T.AssessorRule[](2);
        p.assessors[0] = T.AssessorRule(a, axesA);
        p.assessors[1] = T.AssessorRule(b, axesB);
        vm.prank(consumer);
        return statements.registerPolicy(p);
    }

    // ---------------------------------------------------------------------
    // Units
    // ---------------------------------------------------------------------

    function _entryHash(string memory name, uint8 entry, uint256 version) internal pure returns (bytes32) {
        return keccak256(abi.encode(name, entry, version));
    }

    function _unitInput(string memory name) internal pure returns (T.UnitInput memory input) {
        input.subjectType = keccak256("example");
        input.subjectData = bytes(name);
        input.kind = keccak256("agent");
        input.state = T.OperatingState.Active;
        input.descriptorHash = keccak256(abi.encode(name, "descriptor", uint256(1)));
        input.descriptorURI = "ipfs://descriptor";
        input.entries = new uint8[](12);
        input.entryHashes = new bytes32[](12);
        for (uint8 i = 0; i < 12; ++i) {
            input.entries[i] = i;
            input.entryHashes[i] = _entryHash(name, i, 1);
        }
        input.manifestURI = "ipfs://manifest";
        input.detailsHash = keccak256(abi.encode(name, "registration"));
        input.detailsURI = "ipfs://registration";
    }

    /// @dev Manifest root recomputed from the registry's entries, as an independent implementation would.
    function _rootOf(bytes32 unitId) internal view returns (bytes32) {
        uint256 bitmap = units.unitOf(unitId).entries;
        uint256 count;
        for (uint256 m = bitmap; m != 0; m >>= 1) {
            count += m & 1;
        }
        uint8[] memory entries = new uint8[](count);
        bytes32[] memory hashes = new bytes32[](count);
        uint256 k;
        for (uint256 i = 0; i < 240; ++i) {
            if ((bitmap >> i) & 1 == 1) {
                entries[k] = uint8(i);
                hashes[k] = units.entryOf(unitId, uint8(i));
                ++k;
            }
        }
        return keccak256(abi.encode(T.MANIFEST_DOMAIN, entries, hashes));
    }

    function _register(address ctrl, string memory name) internal returns (bytes32 unitId) {
        vm.prank(ctrl);
        unitId = units.register(_unitInput(name));
    }

    function _registerRanked(address ctrl, string memory name, uint8 rank) internal returns (bytes32 unitId) {
        T.UnitInput memory input = _unitInput(name);
        input.rank = rank;
        if (rank != 0) input.kind = keccak256("composite");
        vm.prank(ctrl);
        unitId = units.register(input);
    }

    function _transitionInput(uint8 kind) internal pure returns (T.TransitionInput memory input) {
        input.kind = kind;
        input.detailsHash = keccak256(abi.encode("transition", kind));
        input.detailsURI = "ipfs://transition";
    }

    /// @dev An upgrade that replaces one manifest entry.
    function _upgrade(address actor, bytes32 unitId, string memory name, uint8 entry, uint256 version) internal {
        T.TransitionInput memory input = _transitionInput(T.KIND_UPGRADE);
        input.entries = new uint8[](1);
        input.entryHashes = new bytes32[](1);
        input.entries[0] = entry;
        input.entryHashes[0] = _entryHash(name, entry, version);
        vm.prank(actor);
        units.transition(unitId, input);
    }

    function _setState(address actor, bytes32 unitId, uint8 kind, T.OperatingState state) internal {
        T.TransitionInput memory input = _transitionInput(kind);
        input.state = state;
        vm.prank(actor);
        units.transition(unitId, input);
    }

    // ---------------------------------------------------------------------
    // Statements
    // ---------------------------------------------------------------------

    /// @dev Union of the minimum dependency masks of the requirements in `coverage`.
    function _dependencies(uint256 coverage) internal view returns (uint256 mask) {
        for (uint8 i = 0; i < 27; ++i) {
            if ((coverage >> i) & 1 == 1) {
                (, uint256 d) = profiles.baselineClass(i + 1);
                mask |= d;
            }
        }
    }

    function _statement(bytes32 unitId, uint8 axis, uint256 coverage, T.Result result)
        internal
        view
        returns (T.StatementInput memory s)
    {
        T.Unit memory u = units.unitOf(unitId);
        uint48 from = uint48(block.timestamp) - 30 * DAY;
        if (u.bornAt != 0 && from < u.bornAt) from = u.bornAt;
        s.unitId = unitId;
        s.profileId = profileId;
        s.axis = axis;
        s.result = result;
        s.coverage = coverage;
        s.dependencies = _dependencies(coverage);
        s.expectedDigest = units.dependencyDigest(unitId, s.dependencies);
        s.methodId = METHOD;
        s.observedFrom = from;
        s.observedTo = uint48(block.timestamp);
        s.validUntil = uint48(block.timestamp) + 90 * DAY;
        s.evidenceHash = keccak256(abi.encode(unitId, axis, coverage, result, block.timestamp));
        s.evidenceURI = "ipfs://statement";
    }

    /// @dev Points a prepared statement at other dependencies and at their current digest.
    function _depend(T.StatementInput memory s, uint256 dependencies) internal view {
        s.dependencies = dependencies;
        s.expectedDigest = units.dependencyDigest(s.unitId, dependencies);
    }

    function _issue(address a, bytes32 unitId, uint8 axis, uint256 coverage, T.Result result) internal returns (bytes32) {
        T.StatementInput memory s = _statement(unitId, axis, coverage, result);
        vm.prank(a);
        return statements.issue(s);
    }

    /// @dev One Satisfied statement per axis, each covering the whole axis.
    function _assessAll(address a, bytes32 unitId) internal {
        _issue(a, unitId, T.AXIS_INFRASTRUCTURE, INFRA, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_ECONOMIC, ECON, T.Result.Satisfied);
    }

    /// @dev Two Satisfied statements per axis: the requirements that depend on the model, and the rest.
    function _assessSplit(address a, bytes32 unitId) internal {
        _issue(a, unitId, T.AXIS_INFRASTRUCTURE, INFRA & ~INFRA_MODEL, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_INFRASTRUCTURE, INFRA_MODEL, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_PROTOCOL, PROTO & ~PROTO_MODEL, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_PROTOCOL, PROTO_MODEL, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_ECONOMIC, ECON & ~ECON_MODEL, T.Result.Satisfied);
        _issue(a, unitId, T.AXIS_ECONOMIC, ECON_MODEL, T.Result.Satisfied);
    }

    /// @dev One Satisfied statement per requirement, in one call.
    function _assessEach(address a, bytes32 unitId) internal {
        T.StatementInput[] memory batch = new T.StatementInput[](27);
        for (uint8 i = 0; i < 27; ++i) {
            (uint8 axis,) = profiles.baselineClass(i + 1);
            batch[i] = _statement(unitId, axis, uint256(1) << i, T.Result.Satisfied);
        }
        vm.prank(a);
        statements.issueBatch(batch);
    }

    function _eval(bytes32 unitId) internal view returns (T.Evaluation memory) {
        return statements.evaluate(unitId, policyId);
    }

    function _assertResult(T.Result actual, T.Result expected) internal pure {
        assertEq(uint8(actual), uint8(expected));
    }
}
