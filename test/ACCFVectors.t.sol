// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-8523/contracts/interfaces/ACCFTypes.sol";
import {IACCFUnits} from "../assets/erc-8523/contracts/interfaces/IACCFUnits.sol";
import {IACCFProfiles} from "../assets/erc-8523/contracts/interfaces/IACCFProfiles.sol";
import {IACCFStatements} from "../assets/erc-8523/contracts/interfaces/IACCFStatements.sol";
import {IACCFEvidenceAdapter} from "../assets/erc-8523/contracts/interfaces/IACCFEvidenceAdapter.sol";
import {ACCFAdapter8419} from "../assets/erc-8523/contracts/adapters/ACCFAdapter8419.sol";
import {ACCFAdapter8468} from "../assets/erc-8523/contracts/adapters/ACCFAdapter8468.sol";
import {ACCFAdapter8490} from "../assets/erc-8523/contracts/adapters/ACCFAdapter8490.sol";

/// @notice Replays the vectors that tools/accf.mjs computes outside Solidity against the contracts.
contract ACCFVectorsTest is ACCFBase {
    string internal constant DIR = "assets/erc-8523/vectors/";

    function _at(string memory prefix, uint256 i, string memory member) internal pure returns (string memory) {
        return string.concat(prefix, "[", vm.toString(i), "]", member);
    }

    function test_constants() public view {
        string memory json = vm.readFile(string.concat(DIR, "constants.json"));
        assertEq(vm.parseJsonBytes32(json, ".manifestDomain.value"), T.MANIFEST_DOMAIN);
        assertEq(vm.parseJsonBytes32(json, ".manifestDomain.value"), keccak256(bytes(vm.parseJsonString(json, ".manifestDomain.text"))));
        assertEq(vm.parseJsonUint(json, ".dependencyBits.authorization"), T.DEP_AUTHORIZATION);
        assertEq(vm.parseJsonUint(json, ".dependencyBits.control"), T.DEP_CONTROL);
        assertEq(vm.parseJsonUint(json, ".dependencyBits.boundary"), T.DEP_BOUNDARY);
        assertEq(vm.parseJsonUint(json, ".dependencyBits.entryMask"), T.ENTRY_MASK);
        assertEq(vm.parseJsonUint(json, ".entries.execution"), T.SEC_EXECUTION);
        assertEq(vm.parseJsonUint(json, ".entries.intelligence"), T.SEC_INTELLIGENCE);
        assertEq(vm.parseJsonUint(json, ".entries.state"), T.SEC_STATE);
        assertEq(vm.parseJsonUint(json, ".entries.capability"), T.SEC_CAPABILITY);
        assertEq(vm.parseJsonUint(json, ".entries.maintenance"), T.SEC_MAINTENANCE);
        assertEq(vm.parseJsonUint(json, ".entries.protocol"), T.SEC_PROTOCOL);
        assertEq(vm.parseJsonUint(json, ".entries.economic"), T.SEC_ECONOMIC);
        assertEq(vm.parseJsonUint(json, ".entries.control"), T.SEC_CONTROL);
        assertEq(vm.parseJsonUint(json, ".entries['scheme:lineage']"), T.SCH_LINEAGE);
        assertEq(vm.parseJsonUint(json, ".entries['scheme:interaction']"), T.SCH_INTERACTION);
        assertEq(vm.parseJsonUint(json, ".entries['scheme:maintenance']"), T.SCH_MAINTENANCE);
        assertEq(vm.parseJsonUint(json, ".entries['scheme:composition']"), T.SCH_COMPOSITION);

        assertEq(vm.parseJsonUint(json, ".results.undetermined"), uint8(T.Result.Undetermined));
        assertEq(vm.parseJsonUint(json, ".results.satisfied"), uint8(T.Result.Satisfied));
        assertEq(vm.parseJsonUint(json, ".results['not-satisfied']"), uint8(T.Result.NotSatisfied));
        assertEq(vm.parseJsonUint(json, ".results['not-applicable']"), uint8(T.Result.NotApplicable));
        assertEq(vm.parseJsonUint(json, ".operatingStates.active"), uint8(T.OperatingState.Active));
        assertEq(vm.parseJsonUint(json, ".operatingStates.degraded"), uint8(T.OperatingState.Degraded));
        assertEq(vm.parseJsonUint(json, ".operatingStates.suspended"), uint8(T.OperatingState.Suspended));
        assertEq(vm.parseJsonUint(json, ".operatingStates.maintenance"), uint8(T.OperatingState.Maintenance));
        assertEq(vm.parseJsonUint(json, ".operatingStates.retired"), uint8(T.OperatingState.Retired));
        assertEq(vm.parseJsonUint(json, ".probeStatus.supported"), uint8(T.ProbeStatus.Supported));
        assertEq(vm.parseJsonUint(json, ".probeStatus['not-supported']"), uint8(T.ProbeStatus.NotSupported));

        assertEq(vm.parseJsonUint(json, ".transitionKinds.registration"), T.KIND_REGISTRATION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.derivation"), T.KIND_DERIVATION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.migration"), T.KIND_MIGRATION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.succession"), T.KIND_SUCCESSION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.repair"), T.KIND_REPAIR);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.upgrade"), T.KIND_UPGRADE);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.composition"), T.KIND_COMPOSITION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.decomposition"), T.KIND_DECOMPOSITION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds['control-change']"), T.KIND_CONTROL_CHANGE);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.retirement"), T.KIND_RETIREMENT);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.suspension"), T.KIND_SUSPENSION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.resumption"), T.KIND_RESUMPTION);
        assertEq(vm.parseJsonUint(json, ".transitionKinds['boundary-change']"), T.KIND_BOUNDARY_CHANGE);
        assertEq(vm.parseJsonUint(json, ".transitionKinds.firstExtension"), T.FIRST_EXTENSION_KIND);

        assertEq(vm.parseJsonUint(json, ".scopes.manifest"), T.SCOPE_MANIFEST);
        assertEq(vm.parseJsonUint(json, ".scopes.state"), T.SCOPE_STATE);
        assertEq(vm.parseJsonUint(json, ".scopes.boundary"), T.SCOPE_BOUNDARY);
        assertEq(vm.parseJsonUint(json, ".scopes.derive"), T.SCOPE_DERIVE);
        assertEq(vm.parseJsonUint(json, ".scopes.succeed"), T.SCOPE_SUCCEED);
        assertEq(vm.parseJsonUint(json, ".scopes.compose"), T.SCOPE_COMPOSE);
        assertEq(vm.parseJsonUint(json, ".scopes.claim"), T.SCOPE_CLAIM);
        assertEq(vm.parseJsonUint(json, ".scopes.firstApplication"), T.FIRST_APPLICATION_SCOPE);

        assertEq(vm.parseJsonUint(json, ".flags.conflict"), T.FLAG_CONFLICT);
        assertEq(vm.parseJsonUint(json, ".flags.adapterError"), T.FLAG_ADAPTER_ERROR);
        assertEq(vm.parseJsonUint(json, ".flags.stale"), T.FLAG_STALE);
        assertEq(vm.parseJsonUint(json, ".flags.revoked"), T.FLAG_REVOKED);
        assertEq(vm.parseJsonUint(json, ".flags.inapplicable"), T.FLAG_INAPPLICABLE);
        assertEq(vm.parseJsonUint(json, ".flags.evidenceLapsed"), T.FLAG_EVIDENCE_LAPSED);
        assertEq(vm.parseJsonUint(json, ".flags.method"), T.FLAG_METHOD);
        assertEq(vm.parseJsonUint(json, ".flags.probeUndetermined"), T.FLAG_PROBE_UNDETERMINED);
        assertEq(vm.parseJsonUint(json, ".flags.state"), T.FLAG_STATE);
        assertEq(vm.parseJsonUint(json, ".flags.notBaseline"), T.FLAG_NOT_BASELINE);
        assertEq(vm.parseJsonUint(json, ".flags.profileDeprecated"), T.FLAG_PROFILE_DEPRECATED);
        assertEq(vm.parseJsonUint(json, ".flags.authorizationLapsed"), T.FLAG_AUTHORIZATION_LAPSED);
        assertEq(vm.parseJsonUint(json, ".flags.evidenceUnverified"), T.FLAG_EVIDENCE_UNVERIFIED);
        assertEq(vm.parseJsonUint(json, ".adapterCall.gas"), statements.ADAPTER_GAS());
        assertEq(vm.parseJsonUint(json, ".adapterCall.reserve"), statements.ADAPTER_RESERVE());
        assertEq(vm.parseJsonUint(json, ".adapterCall.maxValidUntil"), type(uint48).max);

        assertEq(vm.parseJsonBytes32(json, ".methods.example.value"), METHOD);
    }

    function test_adapter_methods() public {
        string memory json = vm.readFile(string.concat(DIR, "constants.json"));
        assertEq(vm.parseJsonBytes32(json, ".methods.adapter8419.value"), new ACCFAdapter8419().methodId());
        assertEq(vm.parseJsonBytes32(json, ".methods.adapter8468.value"), new ACCFAdapter8468().methodId());
        assertEq(vm.parseJsonBytes32(json, ".methods.adapter8490.value"), new ACCFAdapter8490().methodId());
    }

    function test_baseline_table() public view {
        string memory json = vm.readFile(string.concat(DIR, "baseline.json"));
        assertEq(vm.parseJsonUint(json, ".version"), profiles.baselineVersion());
        uint8 count = profiles.baselineClassCount();
        for (uint8 c = 1; c <= count; ++c) {
            assertEq(vm.parseJsonUint(json, _at(".classes", c - 1, ".id")), c);
            (uint8 axis, uint256 dependencies) = profiles.baselineClass(c);
            assertEq(vm.parseJsonUint(json, _at(".classes", c - 1, ".axis")), axis);
            assertEq(vm.parseJsonUint(json, _at(".classes", c - 1, ".mask")), dependencies);
        }
        // the table in the vectors has no class the registry does not know
        assertFalse(vm.keyExistsJson(json, _at(".classes", count, ".id")));
    }

    function _digestsAt(string memory json, bytes32 unit, string memory version) internal view returns (uint256 count) {
        while (vm.keyExistsJson(json, _at(".digests", count, ".mask"))) {
            uint256 mask = vm.parseJsonUint(json, _at(".digests", count, ".mask"));
            assertEq(units.dependencyClosure(unit, mask), vm.parseJsonUint(json, _at(".digests", count, ".closure")));
            assertEq(units.dependencyDigest(unit, mask), vm.parseJsonBytes32(json, _at(".digests", count, version)));
            ++count;
        }
    }

    function _revisionsAt(string memory json, bytes32 unit, string memory version) internal view {
        uint256 i;
        string memory prefix = string.concat(version, ".revisions");
        while (vm.keyExistsJson(json, _at(prefix, i, ".index"))) {
            uint8 entry = uint8(vm.parseJsonUint(json, _at(prefix, i, ".index")));
            assertEq(units.revisionOf(unit, entry), vm.parseJsonUint(json, _at(prefix, i, ".revision")));
            ++i;
        }
        assertGt(i, 0);
    }

    function _changeTo(address owner, bytes32 unit, string memory json, string memory version, uint256[] memory changed) internal {
        T.TransitionInput memory upgrade = _transitionInput(T.KIND_UPGRADE);
        upgrade.entries = new uint8[](changed.length);
        upgrade.entryHashes = new bytes32[](changed.length);
        for (uint256 i = 0; i < changed.length; ++i) {
            upgrade.entries[i] = uint8(changed[i]);
            upgrade.entryHashes[i] = vm.parseJsonBytes32(json, _at(string.concat(version, ".entries"), changed[i], ".commitment"));
        }
        vm.prank(owner);
        units.transition(unit, upgrade);
    }

    function test_manifest_root_and_digests() public {
        string memory json = vm.readFile(string.concat(DIR, "manifest.json"));
        address owner = vm.parseJsonAddress(json, ".unit.controller");

        T.UnitInput memory input = _unitInput("alpha");
        input.subjectType = vm.parseJsonBytes32(json, ".subject.typeHash");
        input.subjectData = vm.parseJsonBytes(json, ".subject.dataHex");
        input.descriptorHash = vm.parseJsonBytes32(json, ".unit.descriptorHash");
        for (uint256 i = 0; i < 12; ++i) {
            assertEq(vm.parseJsonUint(json, _at(".version1.entries", i, ".index")), i);
            input.entryHashes[i] = vm.parseJsonBytes32(json, _at(".version1.entries", i, ".commitment"));
        }
        uint256 relations;
        while (vm.keyExistsJson(json, _at(".relations", relations, ".index"))) ++relations;
        input.relationEntries = new uint8[](relations);
        input.relationMasks = new uint256[](relations);
        for (uint256 i = 0; i < relations; ++i) {
            input.relationEntries[i] = uint8(vm.parseJsonUint(json, _at(".relations", i, ".index")));
            input.relationMasks[i] = vm.parseJsonUint(json, _at(".relations", i, ".mask"));
        }
        assertGt(relations, 0);
        vm.prank(owner);
        bytes32 unit = units.register(input);

        T.Unit memory u = units.unitOf(unit);
        assertEq(u.subjectKey, vm.parseJsonBytes32(json, ".subject.subjectKey"));
        assertEq(u.manifestRoot, vm.parseJsonBytes32(json, ".version1.root"));
        assertEq(u.boundaryVersion, vm.parseJsonUint(json, ".unit.boundaryVersion"));
        assertEq(u.controlVersion, vm.parseJsonUint(json, ".unit.controlVersion"));
        assertEq(u.authorizationRevision, vm.parseJsonUint(json, ".unit.authorizationRevision"));
        _revisionsAt(json, unit, ".version1");
        assertEq(_digestsAt(json, unit, ".version1"), 10);

        // the second version changes exactly the entries the vector names
        uint256[] memory changed = vm.parseJsonUintArray(json, ".version2.changed");
        _changeTo(owner, unit, json, ".version2", changed);
        assertEq(units.unitOf(unit).manifestRoot, vm.parseJsonBytes32(json, ".version2.root"));
        _revisionsAt(json, unit, ".version2");
        _digestsAt(json, unit, ".version2");

        // rolling back restores the root and none of the digests that reach the restored entry
        _changeTo(owner, unit, json, ".version1", changed);
        assertEq(units.unitOf(unit).manifestRoot, vm.parseJsonBytes32(json, ".rollback.root"));
        assertEq(units.unitOf(unit).manifestRoot, vm.parseJsonBytes32(json, ".version1.root"));
        _revisionsAt(json, unit, ".rollback");
        _digestsAt(json, unit, ".version3");
    }

    function test_interface_identifiers() public view {
        string memory json = vm.readFile(string.concat(DIR, "interfaces.json"));
        assertEq(bytes4(uint32(vm.parseJsonUint(json, ".IACCFUnits.interfaceId"))), type(IACCFUnits).interfaceId);
        assertEq(bytes4(uint32(vm.parseJsonUint(json, ".IACCFProfiles.interfaceId"))), type(IACCFProfiles).interfaceId);
        assertEq(bytes4(uint32(vm.parseJsonUint(json, ".IACCFStatements.interfaceId"))), type(IACCFStatements).interfaceId);
        assertEq(bytes4(uint32(vm.parseJsonUint(json, ".IACCFEvidenceAdapter.interfaceId"))), type(IACCFEvidenceAdapter).interfaceId);
    }

    function test_example_profile_matches_the_registry_table() public {
        // the reference profile document lists one requirement per class, in class order, with the class minimum
        string memory json = vm.readFile("assets/erc-8523/examples/profile.json");
        string memory commitments = vm.readFile(string.concat(DIR, "commitments.json"));
        T.Requirement[] memory reqs = _baselineRequirements();
        for (uint256 i = 0; i < reqs.length; ++i) {
            assertEq(vm.parseJsonUint(json, _at(".requirements", i, ".index")), i);
            assertFalse(vm.parseJsonBool(json, _at(".requirements", i, ".conditional")));
        }
        assertFalse(vm.keyExistsJson(json, _at(".requirements", reqs.length, ".index")));
        // and can be published under its document commitment
        bytes32 commitment = vm.parseJsonBytes32(commitments, ".documents.profile");
        vm.prank(publisher);
        bytes32 id = profiles.publish(commitment, "", true, bytes32(0), reqs);
        assertEq(profiles.profileOf(id).contentHash, commitment);
    }
}
