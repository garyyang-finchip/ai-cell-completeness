// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {Script} from "forge-std/Script.sol";
import {KYASchemeRegistry} from "../test/vendor/erc-8419/KYASchemeRegistry.sol";
import {KYARegistry} from "../test/vendor/erc-8419/KYARegistry.sol";
import {ASFSpecificationRegistry} from "../test/vendor/erc-8468/ASFSpecificationRegistry.sol";
import {ASFBindingRegistry} from "../test/vendor/erc-8468/ASFBindingRegistry.sol";
import {AgentMeditationRegistry} from "../test/vendor/erc-8490/AgentMeditationRegistry.sol";

/// @notice Deploys the reference registries of ERC-8419, ERC-8468 and ERC-8490 that the evidence run's
///         adapters read. The sources are the reference implementations of those ERCs, unchanged.
contract ACCFReferences is Script {
    function deploy() external {
        string memory network = vm.envString("NETWORK");
        vm.startBroadcast(vm.envUint("DEPLOYER_PK"));
        KYASchemeRegistry schemes = new KYASchemeRegistry();
        KYARegistry kya = new KYARegistry(address(schemes));
        ASFSpecificationRegistry specs = new ASFSpecificationRegistry();
        ASFBindingRegistry bindings = new ASFBindingRegistry();
        AgentMeditationRegistry meditation = new AgentMeditationRegistry();
        vm.stopBroadcast();

        string memory key = "references";
        vm.serializeAddress(key, "kyaSchemes", address(schemes));
        vm.serializeAddress(key, "kya", address(kya));
        vm.serializeAddress(key, "asfSpecifications", address(specs));
        vm.serializeAddress(key, "asfBindings", address(bindings));
        string memory json = vm.serializeAddress(key, "meditation", address(meditation));
        vm.writeJson(json, string.concat("deployments/", network, "/references.json"));
    }
}
