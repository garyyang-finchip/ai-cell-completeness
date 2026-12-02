// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {Script} from "forge-std/Script.sol";
import {ACCFTypes as T} from "../assets/erc-8523/contracts/interfaces/ACCFTypes.sol";
import {ACCFUnitRegistry} from "../assets/erc-8523/contracts/ACCFUnitRegistry.sol";
import {ACCFProfileRegistry} from "../assets/erc-8523/contracts/ACCFProfileRegistry.sol";
import {ACCFStatementRegistry} from "../assets/erc-8523/contracts/ACCFStatementRegistry.sol";
import {ACCFAdapter8419} from "../assets/erc-8523/contracts/adapters/ACCFAdapter8419.sol";
import {ACCFAdapter8468} from "../assets/erc-8523/contracts/adapters/ACCFAdapter8468.sol";
import {ACCFAdapter8490} from "../assets/erc-8523/contracts/adapters/ACCFAdapter8490.sol";
import {ACCFInteractionGate} from "../assets/erc-8523/contracts/examples/ACCFInteractionGate.sol";
import {IKYASchemeRegistry} from "../test/vendor/erc-8419/interfaces/IKYASchemeRegistry.sol";
import {IKYARegistry} from "../test/vendor/erc-8419/interfaces/IKYARegistry.sol";
import {IKYATypes} from "../test/vendor/erc-8419/interfaces/IKYATypes.sol";
import {IASFSpecificationRegistry} from "../test/vendor/erc-8468/interfaces/IASFSpecificationRegistry.sol";
import {IASFBindingRegistry} from "../test/vendor/erc-8468/interfaces/IASFBindingRegistry.sol";
import {ASFTypes} from "../test/vendor/erc-8468/ASFTypes.sol";
import {IAgentMeditation} from "../test/vendor/erc-8490/IAgentMeditation.sol";

/// @notice Runs the three worked cases of the specification on a network, phase by phase, and writes the
///         result to deployments/<network>/evidence.json. Driven by scripts/evidence-run.sh.
/// @dev    Every account of the run is derived from DEPLOYER_PK. Each phase checks what it expects before
///         it ends; `report` reads everything back from the chain and checks it again.
contract ACCFEvidence is Script {
    uint256 internal constant INFRA = 0x3ff;
    uint256 internal constant PROTO = uint256(0x1ff) << 10;
    uint256 internal constant ECON = uint256(0xff) << 19;
    uint256 internal constant ALL = INFRA | PROTO | ECON;
    // requirements whose dependencies, closed under alpha's declared relations, reach the intelligence section:
    // the Baseline minimum gives classes 2, 4, 14, 21 and 23; the lineage scheme's declared reliance on the
    // model adds 7, 16 and 24
    uint256 internal constant INFRA_MODEL = (1 << 1) | (1 << 3) | (1 << 6);
    uint256 internal constant PROTO_MODEL = (1 << 13) | (1 << 15);
    uint256 internal constant ECON_MODEL = (1 << 20) | (1 << 22) | (1 << 23);
    uint48 internal constant DAY = 86_400;
    bytes32 internal constant METHOD = keccak256("example assessment method, version 1");
    bytes32 internal constant ASF_SUBJECT = keccak256("unit alpha");
    bytes32 internal constant SPEC_HASH = keccak256("example safety specification, version 1");
    bytes32 internal constant CAPACITY = keccak256("capacity entitlement 1");
    bytes32 internal constant SLOT = keccak256("supply and demand");
    bytes32 internal constant RULE_SET = keccak256("ERC-8414");

    string internal network;
    string internal dir;
    string internal base;
    string internal commitments;
    string internal manifest;

    uint256 internal deployerPk;
    uint256 internal controllerAPk;
    uint256 internal controllerBPk;
    uint256 internal controllerGPk;
    uint256 internal assessorPk;
    uint256 internal agentAPk;
    uint256 internal agentBPk;

    ACCFUnitRegistry internal units;
    ACCFProfileRegistry internal profiles;
    ACCFStatementRegistry internal statements;
    ACCFInteractionGate internal gate;
    address internal adapter8419;
    address internal adapter8468;
    address internal adapter8490;
    address internal kyaSchemes;
    address internal kya;
    address internal asfSpecifications;
    address internal asfBindings;
    address internal meditation;
    bytes32 internal profileId;
    bytes32 internal policyId;
    bytes32 internal sustainedPolicyId;

    // ---------------------------------------------------------------------
    // Setup shared by every phase
    // ---------------------------------------------------------------------

    /// @dev The chain a network name stands for. Another name needs EXPECTED_CHAIN_ID.
    function _expectedChainId(string memory name) internal view returns (uint256) {
        bytes32 h = keccak256(bytes(name));
        if (h == keccak256("sepolia")) return 11_155_111;
        if (h == keccak256("mainnet")) return 1;
        if (h == keccak256("local") || h == keccak256("anvil")) return 31_337;
        return vm.envUint("EXPECTED_CHAIN_ID");
    }

    function _init() internal {
        network = vm.envString("NETWORK");
        uint256 expected = _expectedChainId(network);
        require(
            block.chainid == expected,
            string.concat("the endpoint serves chain ", vm.toString(block.chainid), ", NETWORK names chain ", vm.toString(expected))
        );
        dir = string.concat("deployments/", network, "/");
        base = vm.envOr(
            "ACCF_BASE_URI",
            string("https://raw.githubusercontent.com/garyyang-finchip/ai-cell-completeness/main/assets/erc-8523/examples/")
        );
        commitments = vm.readFile("assets/erc-8523/vectors/commitments.json");
        manifest = vm.readFile("assets/erc-8523/vectors/manifest.json");
        deployerPk = vm.envUint("DEPLOYER_PK");
        controllerAPk = _derive("controller-a");
        controllerBPk = _derive("controller-b");
        controllerGPk = _derive("controller-g");
        assessorPk = _derive("assessor");
        agentAPk = _derive("agent-a");
        agentBPk = _derive("agent-b");
    }

    function _load() internal {
        _init();
        string memory state = vm.readFile(string.concat(dir, "state.json"));
        units = ACCFUnitRegistry(vm.parseJsonAddress(state, ".units"));
        profiles = ACCFProfileRegistry(vm.parseJsonAddress(state, ".profiles"));
        statements = ACCFStatementRegistry(vm.parseJsonAddress(state, ".statements"));
        gate = ACCFInteractionGate(vm.parseJsonAddress(state, ".gate"));
        adapter8419 = vm.parseJsonAddress(state, ".adapter8419");
        adapter8468 = vm.parseJsonAddress(state, ".adapter8468");
        adapter8490 = vm.parseJsonAddress(state, ".adapter8490");
        profileId = vm.parseJsonBytes32(state, ".profileId");
        policyId = vm.parseJsonBytes32(state, ".policyId");
        sustainedPolicyId = vm.parseJsonBytes32(state, ".sustainedPolicyId");
        string memory references = vm.readFile(string.concat(dir, "references.json"));
        kyaSchemes = vm.parseJsonAddress(references, ".kyaSchemes");
        kya = vm.parseJsonAddress(references, ".kya");
        asfSpecifications = vm.parseJsonAddress(references, ".asfSpecifications");
        asfBindings = vm.parseJsonAddress(references, ".asfBindings");
        meditation = vm.parseJsonAddress(references, ".meditation");
    }

    function _derive(string memory role) internal view returns (uint256) {
        return uint256(keccak256(abi.encode(deployerPk, "ACCF evidence run", role)));
    }

    function _doc(string memory name) internal view returns (bytes32) {
        return vm.parseJsonBytes32(commitments, string.concat(".documents['", name, "']"));
    }

    function _uri(string memory name) internal view returns (string memory) {
        return string.concat(base, name, ".json");
    }

    /// @dev Units get their identifiers in the order they are registered.
    function _unit(uint256 n) internal view returns (bytes32) {
        return keccak256(abi.encode(block.chainid, address(units), n));
    }

    function _alpha() internal view returns (bytes32) {
        return _unit(1);
    }

    function _child() internal view returns (bytes32) {
        return _unit(2);
    }

    function _beta() internal view returns (bytes32) {
        return _unit(3);
    }

    function _group() internal view returns (bytes32) {
        return _unit(4);
    }

    function _expect(bool condition, string memory what) internal pure {
        require(condition, string.concat("unexpected: ", what));
    }

    // ---------------------------------------------------------------------
    // Inputs
    // ---------------------------------------------------------------------

    function _unitInput(string memory name, string memory descriptor, string memory version, uint8 rank, string memory details)
        internal
        view
        returns (T.UnitInput memory input)
    {
        input.subjectType = keccak256("example");
        input.subjectData = bytes(name);
        input.kind = rank == 0 ? keccak256("agent") : keccak256("composite");
        input.rank = rank;
        input.state = T.OperatingState.Active;
        input.descriptorHash = _doc(descriptor);
        input.descriptorURI = _uri(descriptor);
        input.entries = new uint8[](12);
        input.entryHashes = new bytes32[](12);
        for (uint256 i = 0; i < 12; ++i) {
            input.entries[i] = uint8(i);
            input.entryHashes[i] =
                vm.parseJsonBytes32(manifest, string.concat(".", version, ".entries[", vm.toString(i), "].commitment"));
        }
        input.manifestURI = _uri(keccak256(bytes(version)) == keccak256("version1") ? "case-a/manifest" : "case-a/manifest-upgraded");
        // the relations the manifest declares: the lineage scheme relies on the model
        uint256 relations;
        while (vm.keyExistsJson(manifest, string.concat(".relations[", vm.toString(relations), "].index"))) ++relations;
        input.relationEntries = new uint8[](relations);
        input.relationMasks = new uint256[](relations);
        for (uint256 i = 0; i < relations; ++i) {
            input.relationEntries[i] = uint8(vm.parseJsonUint(manifest, string.concat(".relations[", vm.toString(i), "].index")));
            input.relationMasks[i] = vm.parseJsonUint(manifest, string.concat(".relations[", vm.toString(i), "].mask"));
        }
        input.detailsHash = keccak256(bytes(details));
        input.detailsURI = "";
    }

    function _dependencies(uint256 coverage) internal view returns (uint256 mask) {
        for (uint8 i = 0; i < 27; ++i) {
            if ((coverage >> i) & 1 == 1) {
                (, uint256 d) = profiles.baselineClass(i + 1);
                mask |= d;
            }
        }
    }

    function _statement(bytes32 unitId, uint8 axis, uint256 coverage, bytes32 evidenceHash, string memory evidenceURI)
        internal
        view
        returns (T.StatementInput memory s)
    {
        uint48 bornAt = units.unitOf(unitId).bornAt;
        uint48 from = uint48(block.timestamp) - 30 * DAY;
        s.unitId = unitId;
        s.profileId = profileId;
        s.axis = axis;
        s.result = T.Result.Satisfied;
        s.coverage = coverage;
        s.dependencies = _dependencies(coverage);
        // the state the assessor assessed; the registry refuses the statement if it has changed since
        s.expectedDigest = units.dependencyDigest(unitId, s.dependencies);
        s.methodId = METHOD;
        s.observedFrom = from < bornAt ? bornAt : from;
        s.observedTo = uint48(block.timestamp);
        s.validUntil = uint48(block.timestamp) + (axis == T.AXIS_ECONOMIC ? 45 : 90) * DAY;
        s.evidenceHash = evidenceHash;
        s.evidenceURI = evidenceURI;
    }

    function _ref(address adapter, address source, bytes32 recordId, bytes32 commitment)
        internal
        pure
        returns (T.EvidenceRef[] memory refs)
    {
        refs = new T.EvidenceRef[](1);
        refs[0] = T.EvidenceRef(adapter, source, recordId, commitment, true);
    }

    /// @dev One statement per axis, each covering the whole axis, for a unit without example documents.
    function _assessWhole(bytes32 unitId, string memory label, bool infrastructure) internal {
        uint256 count = infrastructure ? 3 : 2;
        T.StatementInput[] memory batch = new T.StatementInput[](count);
        uint256 k;
        if (infrastructure) {
            batch[k++] = _statement(unitId, T.AXIS_INFRASTRUCTURE, INFRA, keccak256(abi.encode(label, "infrastructure")), "");
        }
        batch[k++] = _statement(unitId, T.AXIS_PROTOCOL, PROTO, keccak256(abi.encode(label, "protocol")), "");
        batch[k++] = _statement(unitId, T.AXIS_ECONOMIC, ECON, keccak256(abi.encode(label, "economic")), "");
        vm.broadcast(assessorPk);
        statements.issueBatch(batch);
    }

    /// @dev The six statements about alpha, on the manifest version it is at. Every Baseline class depends on
    ///      the boundary, so a change of alpha's boundary reopens all of them.
    function _assessAlpha() internal {
        bytes32 alpha = _alpha();
        bool upgraded = units.unitOf(alpha).manifestVersion > 1;
        uint256 root = uint256(IAgentMeditation(meditation).computeRoot(_baselineLayers()));
        T.StatementInput[] memory batch = new T.StatementInput[](6);
        batch[0] = _statement(alpha, T.AXIS_INFRASTRUCTURE, INFRA & ~INFRA_MODEL, _doc("case-a/statement-infrastructure"), _uri("case-a/statement-infrastructure"));
        batch[0].refs = _ref(adapter8490, meditation, bytes32((uint256(1) << 160) | uint256(uint160(vm.addr(controllerAPk)))), bytes32(root));
        batch[1] = _statement(alpha, T.AXIS_INFRASTRUCTURE, INFRA_MODEL, _doc("case-a/statement-infrastructure-model"), _uri("case-a/statement-infrastructure-model"));
        batch[2] = _statement(alpha, T.AXIS_PROTOCOL, PROTO & ~PROTO_MODEL, _doc("case-a/statement-protocol"), _uri("case-a/statement-protocol"));
        batch[2].refs = _ref(adapter8419, kya, _assertionId(), _schemeId());
        batch[3] = _statement(alpha, T.AXIS_PROTOCOL, PROTO_MODEL, _doc("case-a/statement-protocol-model"), _uri("case-a/statement-protocol-model"));
        batch[3].refs = _ref(adapter8468, asfBindings, _bindingId(), ASF_SUBJECT);
        batch[4] = _statement(alpha, T.AXIS_ECONOMIC, ECON & ~ECON_MODEL, _doc("case-a/statement-economic"), _uri("case-a/statement-economic"));
        string memory econModel = upgraded ? "case-a/statement-economic-model-reassessed" : "case-a/statement-economic-model";
        batch[5] = _statement(alpha, T.AXIS_ECONOMIC, ECON_MODEL, _doc(econModel), _uri(econModel));
        vm.broadcast(assessorPk);
        statements.issueBatch(batch);
    }

    function _eval(bytes32 unitId) internal view returns (T.Evaluation memory) {
        return statements.evaluate(unitId, policyId);
    }

    // ---------------------------------------------------------------------
    // Phase: deploy
    // ---------------------------------------------------------------------

    function deploy() external {
        _init();
        uint256 price = vm.envUint("GAS_PRICE_WEI");
        vm.startBroadcast(deployerPk);
        units = new ACCFUnitRegistry();
        profiles = new ACCFProfileRegistry();
        statements = new ACCFStatementRegistry(address(units), address(profiles));
        adapter8419 = address(new ACCFAdapter8419());
        adapter8468 = address(new ACCFAdapter8468());
        adapter8490 = address(new ACCFAdapter8490());

        T.Requirement[] memory reqs = new T.Requirement[](27);
        for (uint8 c = 1; c <= 27; ++c) {
            (uint8 axis, uint256 dependencies) = profiles.baselineClass(c);
            reqs[c - 1] = T.Requirement(axis, c, false, dependencies);
        }
        profileId = profiles.publish(_doc("profile"), _uri("profile"), true, bytes32(0), reqs);

        T.PolicyInput memory p;
        p.profileId = profileId;
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(vm.addr(assessorPk), 7);
        p.mixing = T.MIX_SINGLE_ASSESSOR;
        p.conflictRule = T.CONFLICT_UNDETERMINED;
        p.acceptedStates = uint8(1) << uint8(T.OperatingState.Active);
        p.liveEvidence = true;
        // the surplus requirement, Class 21, counts only on a window that ended within 90 days; no minimum duration,
        // since the derived unit of case B is assessed on its own period, which in this run lasts minutes
        p.windowLimits = new T.WindowLimit[](1);
        p.windowLimits[0] = T.WindowLimit(uint256(1) << 20, 90 days, 0);
        p.contentHash = _doc("policy");
        p.uri = _uri("policy");
        policyId = statements.registerPolicy(p);
        // the same policy for a consumer that relies on a sustained surplus: the window of Class 21 has to have ended
        // within 30 days and to have lasted at least 90 days; the report reads the units of the run under it
        p.windowLimits[0] = T.WindowLimit(uint256(1) << 20, 30 days, 90 days);
        p.contentHash = _doc("policy-sustained");
        p.uri = _uri("policy-sustained");
        sustainedPolicyId = statements.registerPolicy(p);
        gate = new ACCFInteractionGate(address(units), address(statements), policyId);

        payable(vm.addr(controllerAPk)).transfer(vm.envUint("GAS_CONTROLLER_A") * price);
        payable(vm.addr(controllerBPk)).transfer(vm.envUint("GAS_CONTROLLER_B") * price);
        payable(vm.addr(controllerGPk)).transfer(vm.envUint("GAS_CONTROLLER_G") * price);
        payable(vm.addr(assessorPk)).transfer(vm.envUint("GAS_ASSESSOR") * price);
        payable(vm.addr(agentAPk)).transfer(vm.envUint("GAS_AGENT_A") * price);
        payable(vm.addr(agentBPk)).transfer(vm.envUint("GAS_AGENT_B") * price);
        vm.stopBroadcast();

        string memory key = "state";
        vm.serializeAddress(key, "units", address(units));
        vm.serializeAddress(key, "profiles", address(profiles));
        vm.serializeAddress(key, "statements", address(statements));
        vm.serializeAddress(key, "gate", address(gate));
        vm.serializeAddress(key, "adapter8419", adapter8419);
        vm.serializeAddress(key, "adapter8468", adapter8468);
        vm.serializeAddress(key, "adapter8490", adapter8490);
        vm.serializeBytes32(key, "profileId", profileId);
        vm.serializeBytes32(key, "policyId", policyId);
        string memory json = vm.serializeBytes32(key, "sustainedPolicyId", sustainedPolicyId);
        vm.writeJson(json, string.concat(dir, "state.json"));
    }

    // ---------------------------------------------------------------------
    // Records in the three reference registries
    // ---------------------------------------------------------------------

    function _schemeId() internal view returns (bytes32) {
        return keccak256(abi.encode(block.chainid, kyaSchemes, vm.addr(deployerPk), keccak256("example operator verification scheme"), uint256(0)));
    }

    function _specId() internal view returns (bytes32) {
        return IASFSpecificationRegistry(asfSpecifications).computeSpecId(vm.addr(deployerPk), keccak256("ACCF evidence run"));
    }

    function _bindingInput() internal view returns (ASFTypes.BindingInput memory input) {
        input.subjectKey = ASF_SUBJECT;
        input.scopeKey = keccak256("all duties");
        input.specRegistry = asfSpecifications;
        input.specId = _specId();
        input.version = 1;
        input.contentHash = SPEC_HASH;
        input.paramsHash = keccak256("no parameters");
        input.enforcement = ASFTypes.ENFORCED_ACCOUNT | ASFTypes.ENFORCED_RUNTIME;
        input.salt = keccak256("ACCF evidence run");
    }

    function _bindingId() internal view returns (bytes32) {
        return IASFBindingRegistry(asfBindings).computeBindingId(vm.addr(controllerAPk), _bindingInput());
    }

    function _bindingExists(bytes32 bindingId) internal view returns (bool) {
        try IASFBindingRegistry(asfBindings).bindingOf(bindingId) returns (ASFTypes.Binding memory b) {
            return b.adopter != address(0);
        } catch {
            return false;
        }
    }

    function _assertionId() internal view returns (bytes32) {
        bytes32 subjectKey = keccak256(abi.encode(keccak256("example"), bytes("alpha")));
        return IKYARegistry(kya).latestAssertion(subjectKey, _schemeId(), vm.addr(deployerPk));
    }

    function _baselineLayers() internal pure returns (bytes32[4] memory) {
        return [keccak256("runtime"), keccak256("memory and skills"), keccak256("tasks and roles"), keccak256("cognition")];
    }

    // ---------------------------------------------------------------------
    // Case A
    // ---------------------------------------------------------------------

    /// @notice Registration of alpha, its records in the three reference registries, and its first assessment.
    function caseA1() external {
        _load();
        vm.startBroadcast(controllerAPk);
        bytes32 alpha = units.register(_unitInput("alpha", "case-a/descriptor", "version1", 0, "registration of alpha"));
        units.approveAccount(alpha, vm.addr(agentAPk), true);
        vm.stopBroadcast();
        _expect(alpha == _alpha(), "identifier of alpha");
        vm.broadcast(agentAPk);
        units.claimAccount(alpha);

        // an assertion about alpha under a scheme, by the deployer as issuer. Records an earlier run left in
        // reference registries that are reused are reused as well.
        vm.startBroadcast(deployerPk);
        bytes32 schemeId = _schemeId();
        if (!IKYASchemeRegistry(kyaSchemes).schemeExists(schemeId)) {
            IKYATypes.SchemeInput memory scheme;
            scheme.schemeHash = keccak256("example operator verification scheme");
            scheme.levelMask = 3;
            _expect(IKYASchemeRegistry(kyaSchemes).registerScheme(scheme) == schemeId, "scheme identifier");
        }
        bytes32 assertion = _assertionId();
        if (assertion == bytes32(0)) {
            assertion = IKYARegistry(kya).attest(
                IKYATypes.Subject(keccak256("example"), bytes("alpha")),
                schemeId,
                1,
                keccak256("operator verified"),
                uint64(block.timestamp + 180 * DAY),
                "",
                keccak256("verification evidence")
            );
        }
        if (!IASFSpecificationRegistry(asfSpecifications).specificationExists(_specId())) {
            IASFSpecificationRegistry(asfSpecifications).registerSpecification(
                keccak256("ACCF evidence run"), SPEC_HASH, "", new bytes32[](0)
            );
        }
        vm.stopBroadcast();

        // alpha's controller adopts the safety specification and enrolls for self-maintenance records
        vm.startBroadcast(controllerAPk);
        bytes32 binding = _bindingId();
        if (!_bindingExists(binding)) binding = IASFBindingRegistry(asfBindings).adopt(_bindingInput());
        if (!IAgentMeditation(meditation).headOf(vm.addr(controllerAPk)).enrolled) {
            IAgentMeditation.Policy memory policy;
            policy.supportedLayers = 0x0f;
            policy.requiredLayers = 0x01;
            policy.allowedTriggers = 0x0f;
            policy.dueWindow = DAY;
            policy.maxInterval[0] = 30 * DAY;
            IAgentMeditation(meditation).enroll(_baselineLayers(), policy, address(0), 0);
        }
        vm.stopBroadcast();

        _expect(assertion == _assertionId() && binding == _bindingId(), "reference record identifiers");

        // six statements: on each axis, the requirements that depend on the model and the rest
        _assessAlpha();

        _expect(_eval(alpha).cellComplete, "alpha complete after its first assessment");
    }

    /// @notice A lapse outside the manifest, then the upgrade and the reassessment of what it affects.
    function caseA2() external {
        _load();
        bytes32 alpha = _alpha();
        _expect(_eval(alpha).cellComplete, "alpha complete on chain");
        bytes32 binding = _bindingId();

        // the safety binding is suspended: nothing in the manifest changed, the safety statement stops supporting
        vm.broadcast(controllerAPk);
        IASFBindingRegistry(asfBindings).suspend(binding, ASFTypes.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("evidence run"));
        T.Evaluation memory e = _eval(alpha);
        _expect(!e.cellComplete && e.flags == T.FLAG_EVIDENCE_LAPSED && e.open == PROTO_MODEL, "lapse of the safety binding");
        vm.broadcast(controllerAPk);
        IASFBindingRegistry(asfBindings).resume(binding, keccak256("evidence run"));
        _expect(_eval(alpha).cellComplete, "alpha complete after the binding resumed");

        // the model is replaced
        T.TransitionInput memory upgrade;
        upgrade.kind = T.KIND_UPGRADE;
        upgrade.entries = new uint8[](1);
        upgrade.entryHashes = new bytes32[](1);
        upgrade.entries[0] = T.SEC_INTELLIGENCE;
        upgrade.entryHashes[0] = vm.parseJsonBytes32(manifest, ".version2.entries[1].commitment");
        upgrade.manifestURI = _uri("case-a/manifest-upgraded");
        upgrade.detailsHash = _doc("case-a/transition-upgrade");
        upgrade.detailsURI = _uri("case-a/transition-upgrade");
        vm.broadcast(controllerAPk);
        units.transition(alpha, upgrade);
        e = _eval(alpha);
        _expect(!e.cellComplete && e.open == (INFRA_MODEL | PROTO_MODEL | ECON_MODEL), "open requirements after the upgrade");
        _expect(units.unitOf(alpha).manifestRoot == vm.parseJsonBytes32(manifest, ".version2.root"), "root after the upgrade");
        _expect(units.revisionOf(alpha, T.SEC_INTELLIGENCE) == 2, "revision of the intelligence section");

        // the eight affected requirements are assessed again, in three statements
        T.StatementInput[] memory batch = new T.StatementInput[](3);
        batch[0] = _statement(alpha, T.AXIS_INFRASTRUCTURE, INFRA_MODEL, _doc("case-a/statement-infrastructure-model"), _uri("case-a/statement-infrastructure-model"));
        batch[1] = _statement(alpha, T.AXIS_PROTOCOL, PROTO_MODEL, _doc("case-a/statement-protocol-model"), _uri("case-a/statement-protocol-model"));
        batch[1].refs = _ref(adapter8468, asfBindings, binding, ASF_SUBJECT);
        batch[2] = _statement(alpha, T.AXIS_ECONOMIC, ECON_MODEL, _doc("case-a/statement-economic-model-reassessed"), _uri("case-a/statement-economic-model-reassessed"));
        vm.broadcast(assessorPk);
        statements.issueBatch(batch);
        _expect(_eval(alpha).cellComplete, "alpha complete after the reassessment");
    }

    // ---------------------------------------------------------------------
    // Case B
    // ---------------------------------------------------------------------

    /// @notice Derivation of a child from alpha, and registration of the unit that will succeed the child.
    function caseB1() external {
        _load();
        bytes32 alpha = _alpha();

        vm.startBroadcast(controllerAPk);
        units.setDerivationAllowance(
            alpha,
            T.DerivationAllowance({
                enabled: true,
                limits: T.LIMIT_COUNT | T.LIMIT_GENERATION | T.LIMIT_BUDGET,
                maxChildren: 2,
                maxGeneration: 1,
                budget: 100_000000
            })
        );
        T.UnitInput memory childInput = _unitInput("alpha-child-1", "case-b/descriptor-child", "version2", 0, "");
        childInput.detailsHash = _doc("case-b/transition-derivation");
        childInput.detailsURI = _uri("case-b/transition-derivation");
        (bytes32 child,) = units.derive(alpha, childInput, T.DerivationTerms(60_000000, new bytes32[](0)));
        vm.stopBroadcast();
        _expect(child == _child(), "identifier of the child");

        T.Evaluation memory e = _eval(child);
        _expect(!e.cellComplete && e.open == ALL, "the child holds no conclusion");
        e = _eval(alpha);
        _expect(!e.cellComplete && e.open == ALL, "every conclusion about alpha is open after the grant");

        vm.broadcast(controllerBPk);
        bytes32 beta = units.register(_unitInput("member-b", "case-c/descriptor-member-b", "version1", 0, "registration of member-b"));
        _expect(beta == _beta(), "identifier of beta");

        _assessAlpha();
        _assessWhole(beta, "member-b", true);
        _expect(_eval(alpha).cellComplete, "alpha complete after it was assessed again");
        _expect(_eval(beta).cellComplete, "beta complete");
    }

    /// @notice The child's own assessment, then its succession by beta.
    function caseB2() external {
        _load();
        bytes32 child = _child();
        bytes32 beta = _beta();
        _expect(units.unitOf(child).bornAt != 0 && units.unitOf(child).parent == _alpha(), "lineage of the child");

        // the child is assessed on its own period, which starts at its derivation
        _assessWhole(child, "alpha-child-1", true);
        _expect(_eval(child).cellComplete, "child complete on its own record");

        T.SuccessionTerms memory terms;
        terms.claims = new bytes32[](1);
        terms.claims[0] = CAPACITY;
        terms.retirePredecessor = true;
        terms.detailsHash = _doc("case-b/transition-succession");
        terms.detailsURI = _uri("case-b/transition-succession");
        terms.expiry = uint48(block.timestamp) + 7 * DAY;
        vm.startBroadcast(controllerAPk);
        units.claimResource(child, CAPACITY);
        bytes32 proposal = units.proposeSuccession(child, beta, terms);
        vm.stopBroadcast();
        vm.broadcast(controllerBPk);
        units.acceptSuccession(proposal, terms, _doc("case-b/descriptor-successor"), _uri("case-b/descriptor-successor"));

        _expect(units.unitOf(child).state == T.OperatingState.Retired, "the predecessor is retired");
        _expect(units.claimantOf(CAPACITY) == beta, "the claim moved to the successor");
        T.Evaluation memory e = _eval(beta);
        _expect(!e.cellComplete && e.open == ALL, "every conclusion about the successor is open");
        _assessWhole(beta, "member-b after the succession", true);
        _expect(_eval(beta).cellComplete, "beta complete after its boundary was assessed again");
    }

    // ---------------------------------------------------------------------
    // Case C
    // ---------------------------------------------------------------------

    /// @notice A group of alpha and beta, its own assessment, and an interaction between the two members.
    function caseC1() external {
        _load();
        bytes32 alpha = _alpha();
        bytes32 beta = _beta();
        uint48 expiry = uint48(block.timestamp) + 7 * DAY;

        vm.startBroadcast(controllerGPk);
        bytes32 group = units.register(_unitInput("group", "case-c/descriptor-group", "version1", 1, "registration of the group"));
        units.claimAccount(group);
        bytes32 p1 = units.proposeMembership(group, alpha, true, false, _doc("case-c/membership-terms"), _uri("case-c/membership-terms"), expiry);
        vm.stopBroadcast();
        _expect(group == _group(), "identifier of the group");

        vm.broadcast(controllerAPk);
        units.acceptMembership(p1, true); // alpha takes on duties: it declares itself affected
        vm.broadcast(controllerBPk);
        bytes32 p2 = units.proposeMembership(group, beta, false, false, keccak256("membership terms of member-b"), "", expiry);
        vm.broadcast(controllerGPk);
        units.acceptMembership(p2, false);

        _expect(_eval(alpha).open == ALL, "every conclusion about alpha is open after it joined affected");
        _expect(_eval(beta).cellComplete, "beta is unaffected by joining");
        _expect(!_eval(group).cellComplete, "complete members do not make a complete group");

        // alpha's agent may act for alpha on interactions; the grant is part of what alpha is assessed with
        uint256 scope = gate.SCOPE_INTERACT();
        vm.startBroadcast(controllerAPk);
        gate.declareBinding(alpha, SLOT, RULE_SET, 1);
        units.setOperator(alpha, vm.addr(agentAPk), scope, uint48(block.timestamp) + 30 * DAY);
        vm.stopBroadcast();
        vm.broadcast(controllerBPk);
        gate.declareBinding(beta, SLOT, RULE_SET, 1);

        _assessAlpha();
        _assessWhole(group, "group", true);
        _expect(_eval(alpha).cellComplete && _eval(group).cellComplete, "alpha and the group complete");

        // interaction between the two members through the example gate
        vm.broadcast(agentAPk);
        (bytes32 id, ACCFInteractionGate.Refusal ground) = gate.offer(alpha, beta, SLOT, _doc("case-c/interaction-terms"));
        _expect(ground == ACCFInteractionGate.Refusal.None && id != bytes32(0), "the offer stands");
        // beta's agent holds no authorization on this path: the acceptance is refused and the refusal recorded
        vm.broadcast(agentBPk);
        ground = gate.accept(id);
        _expect(ground == ACCFInteractionGate.Refusal.NotAuthorized, "refusal for missing authorization");
        // the grant changes beta's authorization configuration: until beta is assessed with it, beta is not current
        vm.broadcast(controllerBPk);
        units.setOperator(beta, vm.addr(agentBPk), scope, uint48(block.timestamp) + 30 * DAY);
        vm.broadcast(agentBPk);
        ground = gate.accept(id);
        _expect(ground == ACCFInteractionGate.Refusal.NotComplete, "refusal until beta is assessed with the grant");
        _assessWhole(beta, "member-b with its agent's grant", true);
        vm.startBroadcast(agentBPk);
        ground = gate.accept(id);
        gate.deliver(id, keccak256("delivery of the reviewed contract"));
        vm.stopBroadcast();
        _expect(ground == ACCFInteractionGate.Refusal.None, "acceptance once authorized and assessed");
        vm.broadcast(agentAPk);
        gate.acknowledge(id, keccak256("receipt of the reviewed contract"));
        _expect(gate.interactionOf(id).stage == ACCFInteractionGate.Stage.Receipted, "the interaction ended in a receipt");
    }

    /// @notice A member changes its declaration; the group removes the other member, whose kept declaration
    ///         applies; both the group and the members are checked again.
    function caseC2() external {
        _load();
        bytes32 alpha = _alpha();
        bytes32 beta = _beta();
        bytes32 group = _group();
        _expect(_eval(group).cellComplete && _eval(alpha).cellComplete && _eval(beta).cellComplete, "all complete on chain");

        // beta now takes on duties for the group and says so: its boundary-bound conclusions reopen
        vm.broadcast(controllerBPk);
        units.setMembershipDependency(group, beta, true, keccak256("member-b takes on group duties"), "");
        (bool member, bool affected) = units.membershipOf(group, beta);
        _expect(member && affected, "beta's declaration kept");
        _expect(_eval(beta).open == ALL, "every conclusion about beta is open after its declaration");
        _assessWhole(beta, "member-b with group duties", true);

        // the group removes alpha; alpha declared itself affected when it joined, and that declaration applies
        vm.broadcast(controllerGPk);
        units.endMembership(group, alpha, true, false, keccak256("exit of alpha from the group"), "");
        T.Evaluation memory e = _eval(group);
        _expect(!e.cellComplete && e.open == ALL, "the group's conclusions lapsed with its boundary");
        _expect(_eval(alpha).open == ALL, "alpha's conclusions lapsed although alpha reported nothing");

        _assessWhole(group, "group after the exit of alpha", true);
        _assessAlpha();
        _expect(_eval(group).cellComplete && _eval(alpha).cellComplete, "group and alpha complete after reassessment");
    }

    // ---------------------------------------------------------------------
    // Report
    // ---------------------------------------------------------------------

    function _unitJson(string memory key, bytes32 unitId) internal returns (string memory) {
        T.Unit memory u = units.unitOf(unitId);
        T.Evaluation memory e = _eval(unitId);
        vm.serializeBytes32(key, "unitId", unitId);
        vm.serializeAddress(key, "controller", u.controller);
        vm.serializeUint(key, "state", uint8(u.state));
        vm.serializeUint(key, "manifestVersion", u.manifestVersion);
        vm.serializeUint(key, "boundaryVersion", u.boundaryVersion);
        vm.serializeUint(key, "controlVersion", u.controlVersion);
        vm.serializeUint(key, "authorizationRevision", u.authorizationRevision);
        vm.serializeUint(key, "authorizationExpiry", u.authorizationExpiry);
        vm.serializeBytes32(key, "manifestRoot", u.manifestRoot);
        vm.serializeBytes32(key, "parent", u.parent);
        vm.serializeUint(key, "transitions", units.transitionCount(unitId));
        vm.serializeUint(key, "overall", uint8(e.overall));
        vm.serializeUint(key, "flags", e.flags);
        vm.serializeUint(key, "open", e.open);
        vm.serializeBytes32(key, "receipt", e.receipt);
        vm.serializeString(key, "underSustainedPolicy", _sustainedJson(string.concat(key, "-sustained"), unitId));
        return vm.serializeBool(key, "cellComplete", e.cellComplete);
    }

    /// @dev The evaluation of a unit under the policy that asks for a sustained surplus.
    function _sustainedJson(string memory key, bytes32 unitId) internal returns (string memory) {
        T.Evaluation memory e = statements.evaluate(unitId, sustainedPolicyId);
        vm.serializeUint(key, "overall", uint8(e.overall));
        vm.serializeUint(key, "flags", e.flags);
        vm.serializeUint(key, "open", e.open);
        vm.serializeBytes32(key, "receipt", e.receipt);
        return vm.serializeBool(key, "cellComplete", e.cellComplete);
    }

    /// @dev Under the policy that asks for a sustained surplus, a unit whose windows lasted minutes is not complete,
    /// for Class 21 only, and the reason is the window.
    function _expectShortWindow(bytes32 unitId, string memory what) internal view {
        T.Evaluation memory e = statements.evaluate(unitId, sustainedPolicyId);
        _expect(!e.cellComplete && e.flags == T.FLAG_WINDOW && e.open == uint256(1) << 20, what);
    }

    /// @notice Reads the final state back from the chain, checks it and writes evidence.json.
    function report() external {
        _load();
        bytes32 interaction = keccak256(abi.encode(block.chainid, address(gate), uint256(1)));

        _expect(_eval(_alpha()).cellComplete, "alpha complete");
        _expect(units.unitOf(_alpha()).manifestVersion == 2, "alpha at its second manifest version");
        _expect(units.unitOf(_child()).state == T.OperatingState.Retired, "child retired");
        _expect(!_eval(_child()).cellComplete, "a retired unit is no cell");
        _expect(_eval(_beta()).cellComplete, "beta complete");
        _expect(_eval(_group()).cellComplete, "group complete");
        _expect(units.isMember(_group(), _beta()) && !units.isMember(_group(), _alpha()), "membership");
        (, bool affected) = units.membershipOf(_group(), _beta());
        _expect(affected, "beta's declaration kept with its membership");
        _expect(units.revisionOf(_alpha(), T.SEC_INTELLIGENCE) == 2, "revision of alpha's intelligence section");
        _expect(units.claimantOf(CAPACITY) == _beta(), "claim with the successor");
        _expect(units.derivationOf(_alpha()).granted == 60_000000, "budget granted once");
        _expect(gate.interactionOf(interaction).stage == ACCFInteractionGate.Stage.Receipted, "interaction receipted");
        T.Policy memory sustained = statements.policyOf(sustainedPolicyId);
        _expect(
            sustained.windowLimits.length == 1 && sustained.windowLimits[0].maxAge == 30 days
                && sustained.windowLimits[0].minDuration == 90 days,
            "window limit of the sustained policy"
        );
        _expectShortWindow(_alpha(), "alpha under the sustained policy");
        _expectShortWindow(_beta(), "beta under the sustained policy");
        _expectShortWindow(_group(), "group under the sustained policy");

        string memory key = "evidence";
        vm.serializeUint(key, "chainId", block.chainid);
        vm.serializeUint(key, "block", block.number);
        vm.serializeAddress(key, "deployer", vm.addr(deployerPk));
        vm.serializeAddress(key, "units", address(units));
        vm.serializeAddress(key, "profiles", address(profiles));
        vm.serializeAddress(key, "statements", address(statements));
        vm.serializeAddress(key, "gate", address(gate));
        vm.serializeAddress(key, "adapter8419", adapter8419);
        vm.serializeAddress(key, "adapter8468", adapter8468);
        vm.serializeAddress(key, "adapter8490", adapter8490);
        vm.serializeAddress(key, "referenceKya", kya);
        vm.serializeAddress(key, "referenceKyaSchemes", kyaSchemes);
        vm.serializeAddress(key, "referenceAsfBindings", asfBindings);
        vm.serializeAddress(key, "referenceAsfSpecifications", asfSpecifications);
        vm.serializeAddress(key, "referenceMeditation", meditation);
        vm.serializeBytes32(key, "profileId", profileId);
        vm.serializeBytes32(key, "policyId", policyId);
        vm.serializeBytes32(key, "sustainedPolicyId", sustainedPolicyId);
        vm.serializeBytes32(key, "interactionId", interaction);
        vm.serializeUint(key, "interactionStage", uint8(gate.interactionOf(interaction).stage));
        vm.serializeAddress(key, "assessor", vm.addr(assessorPk));
        vm.serializeString(key, "alpha", _unitJson("alpha", _alpha()));
        vm.serializeString(key, "child", _unitJson("child", _child()));
        vm.serializeString(key, "beta", _unitJson("beta", _beta()));
        string memory json = vm.serializeString(key, "group", _unitJson("group", _group()));
        vm.writeJson(json, string.concat(dir, "evidence.json"));
    }
}
