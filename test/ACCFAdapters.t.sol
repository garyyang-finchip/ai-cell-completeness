// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-9999/contracts/interfaces/ACCFTypes.sol";
import {IACCFEvidenceAdapter} from "../assets/erc-9999/contracts/interfaces/IACCFEvidenceAdapter.sol";
import {ACCFAdapter8419} from "../assets/erc-9999/contracts/adapters/ACCFAdapter8419.sol";
import {ACCFAdapter8468} from "../assets/erc-9999/contracts/adapters/ACCFAdapter8468.sol";
import {ACCFAdapter8490} from "../assets/erc-9999/contracts/adapters/ACCFAdapter8490.sol";
import {KYASchemeRegistry} from "./vendor/erc-8419/KYASchemeRegistry.sol";
import {KYARegistry} from "./vendor/erc-8419/KYARegistry.sol";
import {IKYATypes} from "./vendor/erc-8419/interfaces/IKYATypes.sol";
import {ASFSpecificationRegistry} from "./vendor/erc-8468/ASFSpecificationRegistry.sol";
import {ASFBindingRegistry} from "./vendor/erc-8468/ASFBindingRegistry.sol";
import {ASFTypes} from "./vendor/erc-8468/ASFTypes.sol";
import {AgentMeditationRegistry} from "./vendor/erc-8490/AgentMeditationRegistry.sol";
import {IAgentMeditation} from "./vendor/erc-8490/IAgentMeditation.sol";

contract FixedAdapter is IACCFEvidenceAdapter {
    T.ProbeStatus internal immutable _status;

    constructor(T.ProbeStatus status) {
        _status = status;
    }

    function methodId() external pure returns (bytes32) {
        return keccak256("fixed");
    }

    function probe(address, bytes32, address, bytes32, bytes32) external view returns (T.ProbeStatus, uint48) {
        return (_status, 0);
    }
}

contract RevertingAdapter {
    function probe(address, bytes32, address, bytes32, bytes32) external pure returns (uint8, uint48) {
        revert("down");
    }
}

contract ShortAdapter {
    function probe(address, bytes32, address, bytes32, bytes32) external pure returns (uint8) {
        return 1;
    }
}

contract OutOfRangeAdapter {
    function probe(address, bytes32, address, bytes32, bytes32) external pure returns (uint256, uint256) {
        return (7, 0);
    }
}

contract FarFutureAdapter {
    function probe(address, bytes32, address, bytes32, bytes32) external pure returns (uint256, uint256) {
        return (1, uint256(type(uint48).max) + 1);
    }
}

contract GasBurningAdapter {
    function probe(address, bytes32, address, bytes32, bytes32) external view returns (uint256, uint256) {
        uint256 x;
        while (gasleft() > 0) {
            x = uint256(keccak256(abi.encode(x)));
        }
        return (1, x);
    }
}

contract LongAnswerAdapter {
    function probe(address, bytes32, address, bytes32, bytes32) external pure returns (bytes memory) {
        return new bytes(100_000);
    }
}

/// @notice The three reference adapters against the reference registries of the ERCs they read, taken
///         unchanged from the ERCs repository, and the handling of adapter failures.
contract ACCFAdaptersTest is ACCFBase {
    ACCFAdapter8419 internal adapter8419;
    ACCFAdapter8468 internal adapter8468;
    ACCFAdapter8490 internal adapter8490;

    KYASchemeRegistry internal schemes;
    KYARegistry internal kya;
    ASFSpecificationRegistry internal specs;
    ASFBindingRegistry internal bindings;
    AgentMeditationRegistry internal meditation;

    address internal issuer = makeAddr("issuer");
    bytes32 internal unit;
    bytes32 internal livePolicy;

    bytes32 internal schemeId;
    bytes32 internal specId;
    bytes32 internal constant SPEC_HASH = keccak256("safety specification v1");
    bytes32 internal constant ASF_SUBJECT = keccak256("unit alpha");

    function setUp() public override {
        super.setUp();
        adapter8419 = new ACCFAdapter8419();
        adapter8468 = new ACCFAdapter8468();
        adapter8490 = new ACCFAdapter8490();
        schemes = new KYASchemeRegistry();
        kya = new KYARegistry(address(schemes));
        specs = new ASFSpecificationRegistry();
        bindings = new ASFBindingRegistry();
        meditation = new AgentMeditationRegistry();

        unit = _register(controller, "alpha");
        livePolicy = _policy(assessor, T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, true);

        IKYATypes.SchemeInput memory scheme;
        scheme.schemeHash = keccak256("operator verification scheme");
        scheme.levelMask = 3;
        vm.prank(issuer);
        schemeId = schemes.registerScheme(scheme);
        vm.prank(publisher);
        specId = specs.registerSpecification(keccak256("salt"), SPEC_HASH, "ipfs://spec", new bytes32[](0));
    }

    // ---------------------------------------------------------------------
    // Fixtures in the three registries
    // ---------------------------------------------------------------------

    function _attest(bytes memory subjectData, uint64 expiresAt) internal returns (bytes32) {
        IKYATypes.Subject memory subject = IKYATypes.Subject(keccak256("example"), subjectData);
        vm.prank(issuer);
        return kya.attest(subject, schemeId, 1, keccak256("claim"), expiresAt, "", keccak256("evidence"));
    }

    function _adopt(address adopter, bytes32 subjectKey) internal returns (bytes32) {
        ASFTypes.BindingInput memory input;
        input.subjectKey = subjectKey;
        input.scopeKey = keccak256("scope");
        input.specRegistry = address(specs);
        input.specId = specId;
        input.version = 1;
        input.contentHash = SPEC_HASH;
        input.paramsHash = keccak256("params");
        input.enforcement = ASFTypes.ENFORCED_ACCOUNT;
        input.salt = keccak256(abi.encode(adopter, subjectKey));
        vm.prank(adopter);
        return bindings.adopt(input);
    }

    function _enroll(address subject) internal returns (bytes32 root) {
        bytes32[4] memory baseline =
            [keccak256("runtime"), keccak256("memory and skills"), keccak256("tasks and roles"), keccak256("cognition")];
        IAgentMeditation.Policy memory policy;
        policy.supportedLayers = 0x0f;
        policy.requiredLayers = 0x01;
        policy.allowedTriggers = 0x0f;
        policy.dueWindow = DAY;
        policy.maxInterval[0] = 30 * DAY;
        vm.prank(subject);
        meditation.enroll(baseline, policy, address(0), 0);
        return meditation.computeRoot(baseline);
    }

    function _ref(address adapter, address source, bytes32 recordId, bytes32 commitment)
        internal
        pure
        returns (T.EvidenceRef[] memory refs)
    {
        refs = new T.EvidenceRef[](1);
        refs[0] = T.EvidenceRef(adapter, source, recordId, commitment, true);
    }

    function _staticRef(address adapter, address source, bytes32 recordId, bytes32 commitment)
        internal
        pure
        returns (T.EvidenceRef[] memory refs)
    {
        refs = _ref(adapter, source, recordId, commitment);
        refs[0].dynamic = false;
    }

    /// @dev The unit assessed in full, with one statement carrying the given reference.
    function _assessWith(uint8 axis, uint256 coverage, T.EvidenceRef[] memory refs) internal returns (bytes32 id) {
        _assessAll(assessor, unit);
        T.StatementInput memory s = _statement(unit, axis, coverage, T.Result.Satisfied);
        s.refs = refs;
        vm.prank(assessor);
        id = statements.issue(s);
    }

    function _probe(IACCFEvidenceAdapter adapter, address source, bytes32 recordId, bytes32 commitment)
        internal
        view
        returns (T.ProbeStatus status, uint48 validUntil)
    {
        return adapter.probe(address(units), unit, source, recordId, commitment);
    }

    // ---------------------------------------------------------------------
    // ERC-8419
    // ---------------------------------------------------------------------

    function test_8419_assertion_supports_and_lapses_on_revocation() public {
        bytes32 assertion = _attest(bytes("alpha"), uint64(T0 + 60 * DAY));
        (T.ProbeStatus status, uint48 validUntil) = _probe(adapter8419, address(kya), assertion, schemeId);
        assertEq(uint8(status), uint8(T.ProbeStatus.Supported));
        assertEq(validUntil, T0 + 60 * DAY);

        bytes32 id = _assessWith(T.AXIS_PROTOCOL, uint256(1) << 10, _ref(address(adapter8419), address(kya), assertion, schemeId));
        assertEq(statements.evidenceOf(id).length, 1);
        assertTrue(statements.isCellComplete(unit, livePolicy));

        // the issuer withdraws the assertion; nothing in the unit's manifest changed
        bytes32 rootBefore = units.unitOf(unit).manifestRoot;
        vm.prank(issuer);
        kya.revoke(assertion, 1);
        assertEq(units.unitOf(unit).manifestRoot, rootBefore);
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_EVIDENCE_LAPSED);
        assertEq(e.open, uint256(1) << 10);
        (bool applicable, uint32 flags) = statements.applicability(id, true);
        assertFalse(applicable);
        assertEq(flags, T.FLAG_EVIDENCE_LAPSED);
        // without reading it, a dynamic reference leaves a snapshot: the statement keeps its result, the view
        // says the reference was not verified, and the unit is not reported cell-complete on that basis
        (applicable, flags) = statements.applicability(id, false);
        assertTrue(applicable);
        assertEq(flags, T.FLAG_EVIDENCE_UNVERIFIED);
        e = statements.evaluate(unit, policyId);
        _assertResult(e.overall, T.Result.Satisfied);
        assertEq(e.flags, T.FLAG_EVIDENCE_UNVERIFIED);
        assertFalse(e.cellComplete);
    }

    function test_static_reference_does_not_need_reading() public {
        // a reference that records what was examined at issuance, not a condition that has to keep holding
        bytes32 assertion = _attest(bytes("alpha"), 0);
        _assessWith(T.AXIS_PROTOCOL, uint256(1) << 10, _staticRef(address(adapter8419), address(kya), assertion, schemeId));
        assertTrue(statements.isCellComplete(unit, policyId));
        assertTrue(statements.isCellComplete(unit, livePolicy));
        // read live, a static reference is still checked
        vm.prank(issuer);
        kya.revoke(assertion, 1);
        assertFalse(statements.isCellComplete(unit, livePolicy));
        assertTrue(statements.isCellComplete(unit, policyId));
    }

    function test_8419_assertion_expiry() public {
        bytes32 assertion = _attest(bytes("alpha"), uint64(T0 + 10 * DAY));
        _assessWith(T.AXIS_PROTOCOL, uint256(1) << 10, _ref(address(adapter8419), address(kya), assertion, bytes32(0)));
        vm.warp(T0 + 10 * DAY - 1);
        assertTrue(statements.isCellComplete(unit, livePolicy));
        vm.warp(T0 + 10 * DAY);
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_EVIDENCE_LAPSED);
    }

    function test_8419_assertion_about_another_subject_or_scheme() public {
        bytes32 other = _attest(bytes("someone else"), 0);
        (T.ProbeStatus status,) = _probe(adapter8419, address(kya), other, schemeId);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));

        bytes32 own = _attest(bytes("alpha"), 0);
        (status,) = _probe(adapter8419, address(kya), own, keccak256("another scheme"));
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        (status,) = _probe(adapter8419, address(kya), own, bytes32(0));
        assertEq(uint8(status), uint8(T.ProbeStatus.Supported));
        (status,) = _probe(adapter8419, address(kya), keccak256("no such assertion"), bytes32(0));
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
    }

    // ---------------------------------------------------------------------
    // ERC-8468
    // ---------------------------------------------------------------------

    function test_8468_binding_supports_and_lapses_on_suspension() public {
        bytes32 binding = _adopt(controller, ASF_SUBJECT);
        (T.ProbeStatus status,) = _probe(adapter8468, address(bindings), binding, ASF_SUBJECT);
        assertEq(uint8(status), uint8(T.ProbeStatus.Supported));

        bytes32 id = _assessWith(T.AXIS_PROTOCOL, uint256(1) << 13, _ref(address(adapter8468), address(bindings), binding, ASF_SUBJECT));
        assertTrue(statements.isCellComplete(unit, livePolicy));

        // the adoption is suspended; the manifest is as it was
        vm.prank(controller);
        bindings.suspend(binding, ASFTypes.RESTRICT_FULL_STOP, keccak256("response"), keccak256("reason"));
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_EVIDENCE_LAPSED);
        assertEq(e.open, uint256(1) << 13);

        vm.prank(controller);
        bindings.resume(binding, keccak256("resolved"));
        assertTrue(statements.isCellComplete(unit, livePolicy));

        vm.prank(controller);
        bindings.terminate(binding, keccak256("ended"));
        (bool applicable,) = statements.applicability(id, true);
        assertFalse(applicable);
    }

    function test_8468_binding_of_another_adopter_or_subject() public {
        // somebody else adopted the specification for the same subject
        bytes32 foreign = _adopt(stranger, ASF_SUBJECT);
        (T.ProbeStatus status,) = _probe(adapter8468, address(bindings), foreign, ASF_SUBJECT);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));

        // the unit's controller adopted it for another subject
        bytes32 other = _adopt(controller, keccak256("another subject"));
        (status,) = _probe(adapter8468, address(bindings), other, ASF_SUBJECT);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        (status,) = _probe(adapter8468, address(bindings), keccak256("no such binding"), ASF_SUBJECT);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));

        // an account inside the unit's boundary counts as the unit's own adopter
        address agent = makeAddr("agent");
        bytes32 byAgent = _adopt(agent, ASF_SUBJECT);
        (status,) = _probe(adapter8468, address(bindings), byAgent, ASF_SUBJECT);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        vm.prank(controller);
        units.approveAccount(unit, agent, true);
        vm.prank(agent);
        units.claimAccount(unit);
        (status,) = _probe(adapter8468, address(bindings), byAgent, ASF_SUBJECT);
        assertEq(uint8(status), uint8(T.ProbeStatus.Supported));
    }

    // ---------------------------------------------------------------------
    // ERC-8490
    // ---------------------------------------------------------------------

    function test_8490_record_supports_and_lapses_when_overdue() public {
        bytes32 root = _enroll(controller);
        bytes32 recordId = adapter8490.recordIdOf(controller, 1);
        (T.ProbeStatus status, uint48 validUntil) = _probe(adapter8490, address(meditation), recordId, root);
        assertEq(uint8(status), uint8(T.ProbeStatus.Supported));
        assertEq(validUntil, T0 + 30 * DAY);

        _assessWith(T.AXIS_INFRASTRUCTURE, uint256(1) << 4, _ref(address(adapter8490), address(meditation), recordId, root));
        assertTrue(statements.isCellComplete(unit, livePolicy));

        // the required layer was never maintained again; the manifest is as it was
        vm.warp(T0 + 30 * DAY);
        (status,) = _probe(adapter8490, address(meditation), recordId, root);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_EVIDENCE_LAPSED);
        assertEq(e.open, uint256(1) << 4);
    }

    function test_8490_record_of_another_subject_version_or_root() public {
        bytes32 root = _enroll(controller);
        (T.ProbeStatus status,) = _probe(adapter8490, address(meditation), adapter8490.recordIdOf(controller, 1), keccak256("other root"));
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        (status,) = _probe(adapter8490, address(meditation), adapter8490.recordIdOf(controller, 2), root);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        (status,) = _probe(adapter8490, address(meditation), adapter8490.recordIdOf(controller, 1), bytes32(0));
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));

        // a subject outside the unit's boundary
        bytes32 strangerRoot = _enroll(stranger);
        (status,) = _probe(adapter8490, address(meditation), adapter8490.recordIdOf(stranger, 1), strangerRoot);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
        // a subject that never enrolled
        address agent = makeAddr("agent");
        vm.prank(controller);
        units.approveAccount(unit, agent, true);
        vm.prank(agent);
        units.claimAccount(unit);
        (status,) = _probe(adapter8490, address(meditation), adapter8490.recordIdOf(agent, 1), root);
        assertEq(uint8(status), uint8(T.ProbeStatus.NotSupported));
    }

    // ---------------------------------------------------------------------
    // Adapter failures
    // ---------------------------------------------------------------------

    function test_adapter_methods_are_distinct() public view {
        assertTrue(adapter8419.methodId() != adapter8468.methodId());
        assertTrue(adapter8468.methodId() != adapter8490.methodId());
    }

    function test_adapter_error_is_reported_apart_from_a_finding() public {
        address[5] memory broken = [
            address(new RevertingAdapter()),
            address(new ShortAdapter()),
            address(new OutOfRangeAdapter()),
            makeAddr("not a contract"),
            address(adapter8419) // a real adapter pointed at a source that is not a contract
        ];
        for (uint256 i = 0; i < broken.length; ++i) {
            bytes32 fresh = _register(controller, string(abi.encodePacked("unit-", vm.toString(i))));
            _assessAll(assessor, fresh);
            T.StatementInput memory s = _statement(fresh, T.AXIS_PROTOCOL, uint256(1) << 10, T.Result.Satisfied);
            s.refs = _ref(broken[i], makeAddr("no registry"), keccak256("record"), bytes32(0));
            vm.prank(assessor);
            statements.issue(s);
            T.Evaluation memory e = statements.evaluate(fresh, livePolicy);
            // not a pass, not a finding against the unit
            _assertResult(e.axes[1], T.Result.Undetermined);
            _assertResult(e.overall, T.Result.Undetermined);
            assertEq(e.flags, T.FLAG_ADAPTER_ERROR);
            assertFalse(e.cellComplete);
        }
    }

    function test_adapter_cannot_exhaust_or_flood_the_evaluation() public {
        address[3] memory hostile =
            [address(new GasBurningAdapter()), address(new LongAnswerAdapter()), address(new FarFutureAdapter())];
        for (uint256 i = 0; i < hostile.length; ++i) {
            bytes32 fresh = _register(controller, string(abi.encodePacked("hostile-", vm.toString(i))));
            _assessAll(assessor, fresh);
            // the eight references a statement may carry, all pointing at the hostile adapter
            T.StatementInput memory s = _statement(fresh, T.AXIS_PROTOCOL, uint256(1) << 10, T.Result.Satisfied);
            s.refs = new T.EvidenceRef[](8);
            for (uint256 j = 0; j < 8; ++j) {
                s.refs[j] = T.EvidenceRef(hostile[i], address(kya), bytes32(j), bytes32(0), true);
            }
            vm.prank(assessor);
            statements.issue(s);
            // the evaluation completes within an ordinary call budget and reports the adapter error
            T.Evaluation memory e = statements.evaluate{gas: 30_000_000}(fresh, livePolicy);
            assertEq(e.flags, T.FLAG_ADAPTER_ERROR);
            _assertResult(e.axes[1], T.Result.Undetermined);
            assertFalse(e.cellComplete);
        }
    }

    function test_result_does_not_depend_on_the_callers_gas() public {
        bytes32 assertion = _attest(bytes("alpha"), 0);
        _assessAll(assessor, unit);
        _assessWith(T.AXIS_PROTOCOL, uint256(1) << 10, _ref(address(adapter8419), address(kya), assertion, schemeId));
        T.Evaluation memory full = statements.evaluate(unit, livePolicy);
        assertTrue(full.cellComplete);
        // with too little gas to give the adapter its allowance, the evaluation stops instead of reporting
        // an adapter error that the caller produced
        bytes memory call = abi.encodeCall(statements.evaluate, (unit, livePolicy));
        for (uint256 budget = 150_000; budget <= 600_000; budget += 50_000) {
            (bool ok, bytes memory out) = address(statements).staticcall{gas: budget}(call);
            if (ok) {
                T.Evaluation memory e = abi.decode(out, (T.Evaluation));
                assertEq(e.flags, full.flags);
                assertEq(e.cellComplete, full.cellComplete);
                assertEq(e.receipt, full.receipt);
            }
        }
        (bool short,) = address(statements).staticcall{gas: 200_000}(call);
        assertFalse(short);
    }

    function test_adapter_that_cannot_determine() public {
        FixedAdapter undetermined = new FixedAdapter(T.ProbeStatus.Undetermined);
        _assessWith(T.AXIS_PROTOCOL, uint256(1) << 10, _ref(address(undetermined), address(kya), keccak256("record"), bytes32(0)));
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.flags, T.FLAG_PROBE_UNDETERMINED);
    }

    function test_every_reference_of_a_statement_has_to_hold() public {
        bytes32 assertion = _attest(bytes("alpha"), 0);
        bytes32 binding = _adopt(controller, ASF_SUBJECT);
        _assessAll(assessor, unit);
        T.StatementInput memory s = _statement(unit, T.AXIS_PROTOCOL, PROTO, T.Result.Satisfied);
        s.refs = new T.EvidenceRef[](2);
        s.refs[0] = T.EvidenceRef(address(adapter8419), address(kya), assertion, schemeId, true);
        s.refs[1] = T.EvidenceRef(address(adapter8468), address(bindings), binding, ASF_SUBJECT, true);
        vm.prank(assessor);
        statements.issue(s);
        assertTrue(statements.isCellComplete(unit, livePolicy));
        vm.prank(controller);
        bindings.terminate(binding, keccak256("ended"));
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        assertEq(e.open, PROTO);
        assertEq(e.flags, T.FLAG_EVIDENCE_LAPSED);
    }

    function test_a_reference_supports_its_proposition_and_not_the_axis() public {
        // an active safety binding, an active assertion and a fresh maintenance record exist
        _attest(bytes("alpha"), 0);
        _adopt(controller, ASF_SUBJECT);
        _enroll(controller);
        // and no assessor stated anything: the records by themselves establish nothing here
        T.Evaluation memory e = statements.evaluate(unit, livePolicy);
        _assertResult(e.overall, T.Result.Undetermined);
        assertEq(e.open, INFRA | PROTO | ECON);
    }
}
