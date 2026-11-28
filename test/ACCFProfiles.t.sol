// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.28;

import {ACCFBase} from "./ACCFBase.sol";
import {ACCFTypes as T} from "../assets/erc-9999/contracts/interfaces/ACCFTypes.sol";
import {ACCFErrors} from "../assets/erc-9999/contracts/ACCFErrors.sol";
import {IACCFProfiles} from "../assets/erc-9999/contracts/interfaces/IACCFProfiles.sol";

/// @notice Profiles and the Baseline class table.
contract ACCFProfilesTest is ACCFBase {
    function test_baseline_table_shape() public view {
        assertEq(profiles.baselineVersion(), 1);
        assertEq(profiles.baselineClassCount(), 27);
        for (uint8 c = 1; c <= 27; ++c) {
            (uint8 axis, uint256 dependencies) = profiles.baselineClass(c);
            assertEq(axis, c <= 10 ? T.AXIS_INFRASTRUCTURE : c <= 19 ? T.AXIS_PROTOCOL : T.AXIS_ECONOMIC);
            assertTrue(dependencies != 0);
            assertEq(dependencies & ~T.DEPENDENCY_MASK, 0);
        }
    }

    function test_baseline_capability_classes_share_their_scheme() public view {
        // the three parts of one lifecycle capability depend on the same scheme entry
        uint8[3][4] memory parts = [[7, 16, 24], [8, 17, 25], [9, 18, 26], [10, 19, 27]];
        for (uint8 capability = 0; capability < 4; ++capability) {
            uint256 scheme = uint256(1) << (T.SCH_LINEAGE + capability);
            for (uint8 axis = 0; axis < 3; ++axis) {
                (uint8 classAxis, uint256 dependencies) = profiles.baselineClass(parts[capability][axis]);
                assertEq(classAxis, axis);
                assertEq(dependencies & scheme, scheme);
                assertEq(dependencies & (uint256(0xf) << T.SCH_LINEAGE), scheme);
            }
        }
    }

    function test_baseline_class_out_of_range() public {
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(0)));
        profiles.baselineClass(0);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(28)));
        profiles.baselineClass(28);
    }

    function test_published_profile() public view {
        T.Profile memory p = profiles.profileOf(profileId);
        assertEq(p.publisher, publisher);
        assertTrue(p.baseline);
        assertFalse(p.deprecated);
        assertEq(p.count, 27);
        assertEq(p.axisMasks[0], INFRA);
        assertEq(p.axisMasks[1], PROTO);
        assertEq(p.axisMasks[2], ECON);
        assertEq(p.conditionalMask, 0);
        assertEq(profileId, profiles.computeProfileId(publisher, keccak256("baseline profile")));
        assertEq(profiles.requirementsOf(profileId).length, 27);
        assertEq(profiles.requirementOf(profileId, 20).baselineClass, 21);
        assertTrue(profiles.profileExists(profileId));
    }

    function test_baseline_profile_cannot_leave_a_class_out() public {
        for (uint8 missing = 1; missing <= 27; ++missing) {
            T.Requirement[] memory all = _baselineRequirements();
            T.Requirement[] memory reqs = new T.Requirement[](26);
            uint256 k;
            for (uint8 c = 1; c <= 27; ++c) {
                if (c != missing) reqs[k++] = all[c - 1];
            }
            vm.expectRevert(abi.encodeWithSelector(ACCFErrors.BaselineClassMissing.selector, missing));
            profiles.publish(keccak256(abi.encode("thin", missing)), "", true, bytes32(0), reqs);
        }
    }

    function test_requirement_cannot_weaken_its_class() public {
        T.Requirement[] memory reqs = _baselineRequirements();
        // the surplus class without the intelligence supply section
        reqs[20].dependencies &= ~(uint256(1) << T.SEC_INTELLIGENCE);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.BaselineDependencyOmitted.selector, uint256(20), uint8(21)));
        profiles.publish(keccak256("weak"), "", true, bytes32(0), reqs);
        // the same holds for a profile that does not claim the Baseline
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.BaselineDependencyOmitted.selector, uint256(20), uint8(21)));
        profiles.publish(keccak256("weak"), "", false, bytes32(0), reqs);

        reqs = _baselineRequirements();
        reqs[11].conditional = true;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.BaselineConditional.selector, uint256(11), uint8(12)));
        profiles.publish(keccak256("conditional"), "", true, bytes32(0), reqs);

        reqs = _baselineRequirements();
        reqs[5].axis = T.AXIS_ECONOMIC;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(5)));
        profiles.publish(keccak256("moved"), "", true, bytes32(0), reqs);
    }

    function test_profile_may_add_and_strengthen() public {
        T.Requirement[] memory base = _baselineRequirements();
        T.Requirement[] memory reqs = new T.Requirement[](29);
        for (uint256 i = 0; i < 27; ++i) {
            reqs[i] = base[i];
        }
        // a stricter surplus requirement, an added conditional one and an added unconditional one
        reqs[20].dependencies |= uint256(1) << T.SEC_MAINTENANCE;
        reqs[27] = T.Requirement(T.AXIS_INFRASTRUCTURE, 0, true, uint256(1) << 40);
        reqs[28] = T.Requirement(T.AXIS_PROTOCOL, 0, false, uint256(1) << T.SEC_PROTOCOL);
        vm.prank(publisher);
        bytes32 stricter = profiles.publish(keccak256("stricter"), "ipfs://stricter", true, profileId, reqs);
        T.Profile memory p = profiles.profileOf(stricter);
        assertEq(p.supersedes, profileId);
        assertEq(p.count, 29);
        assertEq(p.conditionalMask, uint256(1) << 27);
        assertEq(p.axisMasks[0], INFRA | (uint256(1) << 27));
        assertEq(p.axisMasks[1], PROTO | (uint256(1) << 28));

        (uint256 dependencies, bool allConditional) = profiles.resolveCoverage(stricter, T.AXIS_INFRASTRUCTURE, uint256(1) << 27);
        assertEq(dependencies, uint256(1) << 40);
        assertTrue(allConditional);
        (, allConditional) = profiles.resolveCoverage(stricter, T.AXIS_INFRASTRUCTURE, (uint256(1) << 27) | 1);
        assertFalse(allConditional);
    }

    function test_publish_refuses_malformed_input() public {
        T.Requirement[] memory reqs = _baselineRequirements();
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.ProfileExists.selector, profileId));
        vm.prank(publisher);
        profiles.publish(keccak256("baseline profile"), "", true, bytes32(0), reqs);

        vm.expectRevert(ACCFErrors.TooManyRequirements.selector);
        profiles.publish(keccak256("empty"), "", false, bytes32(0), new T.Requirement[](0));
        vm.expectRevert(ACCFErrors.TooManyRequirements.selector);
        profiles.publish(keccak256("large"), "", false, bytes32(0), new T.Requirement[](257));

        reqs[0].dependencies = 0;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(0)));
        profiles.publish(keccak256("no dependency"), "", true, bytes32(0), reqs);
        reqs = _baselineRequirements();
        reqs[0].dependencies |= uint256(1) << 250;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(0)));
        profiles.publish(keccak256("reserved bit"), "", true, bytes32(0), reqs);
        reqs = _baselineRequirements();
        reqs[3].axis = 3;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(3)));
        profiles.publish(keccak256("axis"), "", true, bytes32(0), reqs);
        reqs = _baselineRequirements();
        reqs[3].baselineClass = 28;
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.InvalidRequirement.selector, uint256(3)));
        profiles.publish(keccak256("class"), "", true, bytes32(0), reqs);

        // a profile supersedes only a profile of the same publisher
        reqs = _baselineRequirements();
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotPublisher.selector, profileId, stranger));
        vm.prank(stranger);
        profiles.publish(keccak256("successor"), "", true, profileId, reqs);
    }

    function test_resolve_coverage() public {
        (uint256 dependencies, bool allConditional) = profiles.resolveCoverage(profileId, T.AXIS_ECONOMIC, ECON_MODEL);
        assertEq(dependencies, _dependencies(ECON_MODEL));
        assertFalse(allConditional);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.CoverageOffAxis.selector, ECON_MODEL));
        profiles.resolveCoverage(profileId, T.AXIS_PROTOCOL, ECON_MODEL);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.CoverageOffAxis.selector, uint256(1) << 27));
        profiles.resolveCoverage(profileId, T.AXIS_INFRASTRUCTURE, uint256(1) << 27);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.CoverageOffAxis.selector, uint256(0)));
        profiles.resolveCoverage(profileId, T.AXIS_INFRASTRUCTURE, 0);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.UnknownProfile.selector, keccak256("none")));
        profiles.resolveCoverage(keccak256("none"), T.AXIS_INFRASTRUCTURE, 1);
    }

    function test_deprecation_is_reported_and_changes_nothing() public {
        bytes32 unit = _register(controller, "alpha");
        _assessAll(assessor, unit);
        vm.expectRevert(abi.encodeWithSelector(ACCFErrors.NotPublisher.selector, profileId, stranger));
        vm.prank(stranger);
        profiles.deprecate(profileId, keccak256("reason"));
        vm.prank(publisher);
        profiles.deprecate(profileId, keccak256("reason"));
        T.Evaluation memory e = _eval(unit);
        assertTrue(e.cellComplete);
        assertEq(e.flags, T.FLAG_PROFILE_DEPRECATED);
    }

    function test_profile_without_baseline_never_gives_a_cell() public {
        // a maturity profile that asks for two things only
        T.Requirement[] memory reqs = new T.Requirement[](2);
        reqs[0] = T.Requirement(T.AXIS_INFRASTRUCTURE, 0, false, uint256(1) << T.SEC_EXECUTION);
        reqs[1] = T.Requirement(T.AXIS_ECONOMIC, 0, false, uint256(1) << T.SEC_ECONOMIC);
        bytes32 thin = profiles.publish(keccak256("sponsored stage"), "", false, bytes32(0), reqs);
        assertFalse(profiles.profileOf(thin).baseline);

        bytes32 unit = _register(controller, "alpha");
        T.StatementInput memory s = _statement(unit, T.AXIS_INFRASTRUCTURE, 1, T.Result.Satisfied);
        s.profileId = thin;
        s.dependencies = uint256(1) << T.SEC_EXECUTION;
        vm.prank(assessor);
        statements.issue(s);
        s = _statement(unit, T.AXIS_ECONOMIC, 2, T.Result.Satisfied);
        s.profileId = thin;
        s.dependencies = uint256(1) << T.SEC_ECONOMIC;
        vm.prank(assessor);
        statements.issue(s);

        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.profileId = thin;
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        bytes32 thinPolicy = statements.registerPolicy(p);

        // the axis the profile left empty is undetermined, and the profile is not a Baseline profile
        T.Evaluation memory e = statements.evaluate(unit, thinPolicy);
        _assertResult(e.axes[0], T.Result.Satisfied);
        _assertResult(e.axes[1], T.Result.Undetermined);
        _assertResult(e.axes[2], T.Result.Satisfied);
        _assertResult(e.overall, T.Result.Undetermined);
        assertFalse(e.baseline);
        assertFalse(e.cellComplete);
        assertEq(e.flags, T.FLAG_NOT_BASELINE);
    }

    function test_three_axis_profile_without_baseline_is_still_not_a_cell() public {
        T.Requirement[] memory reqs = new T.Requirement[](3);
        reqs[0] = T.Requirement(T.AXIS_INFRASTRUCTURE, 0, false, uint256(1) << T.SEC_EXECUTION);
        reqs[1] = T.Requirement(T.AXIS_PROTOCOL, 0, false, uint256(1) << T.SEC_PROTOCOL);
        reqs[2] = T.Requirement(T.AXIS_ECONOMIC, 0, false, uint256(1) << T.SEC_ECONOMIC);
        bytes32 thin = profiles.publish(keccak256("three lines"), "", false, bytes32(0), reqs);
        bytes32 unit = _register(controller, "alpha");
        for (uint8 axis = 0; axis < 3; ++axis) {
            T.StatementInput memory s = _statement(unit, axis, uint256(1) << axis, T.Result.Satisfied);
            s.profileId = thin;
            s.dependencies = reqs[axis].dependencies;
            vm.prank(assessor);
            statements.issue(s);
        }
        T.PolicyInput memory p = _policyInput(T.MIX_SINGLE_ASSESSOR, T.CONFLICT_UNDETERMINED, false);
        p.profileId = thin;
        p.assessors = new T.AssessorRule[](1);
        p.assessors[0] = T.AssessorRule(assessor, 7);
        T.Evaluation memory e = statements.evaluate(unit, statements.registerPolicy(p));
        _assertResult(e.overall, T.Result.Satisfied);
        assertFalse(e.cellComplete);
        assertFalse(statements.isCellComplete(unit, statements.registerPolicy(p)));
    }

    function test_interface_support() public view {
        assertTrue(profiles.supportsInterface(type(IACCFProfiles).interfaceId));
        assertTrue(profiles.supportsInterface(0x01ffc9a7));
        assertFalse(profiles.supportsInterface(0xffffffff));
    }
}
