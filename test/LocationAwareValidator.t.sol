// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {OpenClawPlugin} from "../contracts/OpenClawPlugin.sol";
import {LocationAwareValidator} from "../contracts/LocationAwareValidator.sol";
import {IOpenClawPlugin} from "../contracts/interfaces/IOpenClawPlugin.sol";
import {IERC8004Validator} from "../contracts/interfaces/IERC8004Validator.sol";

/// @title LocationAwareValidatorTest
/// @notice End-to-end tests for the LocationAwareValidator.
///         Covers the full validate() flow including proof decoding,
///         signature check, spatial constraint, and task-result validation.
contract LocationAwareValidatorTest is Test {

    OpenClawPlugin plugin;
    LocationAwareValidator validator;

    uint256 constant SIGNER_PK = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    address signerAddr;

    // Amsterdam: 52.3676°N, 4.9041°E  (micro-degrees)
    int256 constant AMS_LAT = 52_367_600;
    int256 constant AMS_LNG = 4_904_100;

    uint256 constant TASK_ID = 7;
    address constant AGENT = address(0xA9e7);

    function setUp() public {
        signerAddr = vm.addr(SIGNER_PK);
        plugin    = new OpenClawPlugin(signerAddr);
        validator = new LocationAwareValidator(address(plugin));
    }

    // ─── Constructor ─────────────────────────────────────────────────────────

    function test_constructor_setsOpenClaw() public view {
        assertEq(address(validator.openClaw()), address(plugin));
    }

    function test_constructor_rejectsZeroPlugin() public {
        vm.expectRevert("Validator: zero plugin");
        new LocationAwareValidator(address(0));
    }

    // ─── registerConstraint ──────────────────────────────────────────────────

    function test_registerConstraint_onlyOwner() public {
        IOpenClawPlugin.SpatialConstraint memory c = _constraint(AMS_LAT, AMS_LNG, 50, 80);
        vm.prank(makeAddr("attacker"));
        vm.expectRevert("Validator: not owner");
        validator.registerConstraint(TASK_ID, c);
    }

    function test_registerConstraint_storesConstraint() public {
        IOpenClawPlugin.SpatialConstraint memory c = _constraint(AMS_LAT, AMS_LNG, 50, 80);
        validator.registerConstraint(TASK_ID, c);
        (IOpenClawPlugin.SpatialConstraint memory stored, bool exists) = validator.getConstraint(TASK_ID);
        assertTrue(exists);
        assertEq(stored.centerLat,      c.centerLat);
        assertEq(stored.radiusMeters,   c.radiusMeters);
        assertEq(stored.minCredibility, c.minCredibility);
    }

    function test_registerConstraint_emitsEvent() public {
        IOpenClawPlugin.SpatialConstraint memory c = _constraint(AMS_LAT, AMS_LNG, 50, 80);
        vm.expectEmit(true, false, false, false, address(validator));
        emit LocationAwareValidator.ConstraintRegistered(TASK_ID, c);
        validator.registerConstraint(TASK_ID, c);
    }

    // ─── validate() — happy path ──────────────────────────────────────────────

    function test_validate_happyPath_withConstraint() public {
        // Register a 50m radius constraint around Amsterdam
        validator.registerConstraint(TASK_ID, _constraint(AMS_LAT, AMS_LNG, 50, 80));

        // Build a valid proof at Amsterdam with high credibility
        IOpenClawPlugin.LocationProof memory proof = _signedProof(AMS_LAT, AMS_LNG, 90, SIGNER_PK);

        bytes memory result   = abi.encode("inspection complete");
        bytes memory metadata = abi.encode(proof);

        bool valid = validator.validate(TASK_ID, AGENT, result, metadata);
        assertTrue(valid);
    }

    function test_validate_happyPath_noConstraint() public {
        // No constraint registered for this taskId
        IOpenClawPlugin.LocationProof memory proof = _signedProof(AMS_LAT, AMS_LNG, 90, SIGNER_PK);
        bytes memory result   = abi.encode("any result");
        bytes memory metadata = abi.encode(proof);

        bool valid = validator.validate(99, AGENT, result, metadata);
        assertTrue(valid);
    }

    // ─── validate() — failure cases ──────────────────────────────────────────

    function test_validate_revertsOnBadAstralSignature() public {
        validator.registerConstraint(TASK_ID, _constraint(AMS_LAT, AMS_LNG, 50, 80));

        uint256 wrongPk = 0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef;
        IOpenClawPlugin.LocationProof memory proof = _signedProof(AMS_LAT, AMS_LNG, 90, wrongPk);

        bytes memory result   = abi.encode("inspection");
        bytes memory metadata = abi.encode(proof);

        vm.expectRevert("Validator: invalid Astral signature");
        validator.validate(TASK_ID, AGENT, result, metadata);
    }

    function test_validate_revertsWhenOutsideRadius() public {
        // Register 50m radius
        validator.registerConstraint(TASK_ID, _constraint(AMS_LAT, AMS_LNG, 50, 80));

        // Proof 1km north of Amsterdam
        int256 farLat = AMS_LAT + 9_000; // ~1 km north
        IOpenClawPlugin.LocationProof memory proof = _signedProof(farLat, AMS_LNG, 90, SIGNER_PK);

        bytes memory result   = abi.encode("spoofed result");
        bytes memory metadata = abi.encode(proof);

        vm.expectRevert("Validator: location constraint not met");
        validator.validate(TASK_ID, AGENT, result, metadata);
    }

    function test_validate_revertsWhenCredibilityTooLow() public {
        // Register constraint requiring 80% credibility
        validator.registerConstraint(TASK_ID, _constraint(AMS_LAT, AMS_LNG, 500, 80));

        // Proof at correct location but credibility = 60
        IOpenClawPlugin.LocationProof memory proof = _signedProof(AMS_LAT, AMS_LNG, 60, SIGNER_PK);

        bytes memory result   = abi.encode("result");
        bytes memory metadata = abi.encode(proof);

        vm.expectRevert("Validator: location constraint not met");
        validator.validate(TASK_ID, AGENT, result, metadata);
    }

    function test_validate_returnsFalseOnEmptyResult() public {
        // No spatial constraint — default _validateTaskResult rejects empty result
        IOpenClawPlugin.LocationProof memory proof = _signedProof(AMS_LAT, AMS_LNG, 90, SIGNER_PK);
        bytes memory metadata = abi.encode(proof);

        bool valid = validator.validate(TASK_ID, AGENT, new bytes(0), metadata);
        assertFalse(valid);
    }

    // ─── validate() emits event ───────────────────────────────────────────────

    function test_validate_emitsTaskValidatedEvent() public {
        IOpenClawPlugin.LocationProof memory proof = _signedProof(AMS_LAT, AMS_LNG, 90, SIGNER_PK);
        bytes memory result   = abi.encode("ok");
        bytes memory metadata = abi.encode(proof);

        vm.expectEmit(true, true, false, true, address(validator));
        emit LocationAwareValidator.TaskValidated(TASK_ID, AGENT, true);
        validator.validate(TASK_ID, AGENT, result, metadata);
    }

    // ─── Helpers ─────────────────────────────────────────────────────────────

    function _constraint(
        int256 lat, int256 lng,
        uint256 radius, uint256 minCred
    ) internal pure returns (IOpenClawPlugin.SpatialConstraint memory) {
        return IOpenClawPlugin.SpatialConstraint({
            centerLat:      lat,
            centerLng:      lng,
            radiusMeters:   radius,
            minCredibility: minCred
        });
    }

    function _signedProof(int256 lat, int256 lng, uint256 credibility, uint256 pk)
        internal view returns (IOpenClawPlugin.LocationProof memory proof)
    {
        proof = IOpenClawPlugin.LocationProof({
            latitude:        lat,
            longitude:       lng,
            accuracy:        10,
            timestamp:       block.timestamp,
            credibility:     credibility,
            teeAttestation:  hex"cafebabe",
            astralSignature: new bytes(65)
        });
        proof.astralSignature = _sign(proof, pk);
    }

    function _sign(IOpenClawPlugin.LocationProof memory proof, uint256 pk)
        internal pure returns (bytes memory)
    {
        bytes32 h = keccak256(abi.encode(
            proof.latitude,
            proof.longitude,
            proof.accuracy,
            proof.timestamp,
            proof.credibility,
            keccak256(proof.teeAttestation)
        ));
        bytes32 digest = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", h));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        return abi.encodePacked(r, s, v);
    }
}
