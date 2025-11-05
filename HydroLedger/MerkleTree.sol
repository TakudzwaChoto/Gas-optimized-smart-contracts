// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

contract MerkleTree {
    bytes32[] public leafHashes;
    mapping(bytes32 => bool) public existingHashes;

    function hashData(string memory data) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(data));
    }

    function addData(string memory data) internal {
        bytes32 hash = hashData(data);

        require(!existingHashes[hash], "flagged as counterfeit item");

        existingHashes[hash] = true;
        leafHashes.push(hash);
    }

    function merkleRoot() public view returns (bytes32) {
        require(leafHashes.length > 0, "No leaf hashes available to build the Merkle tree.");

        bytes32[] memory current = leafHashes;
        while (current.length > 1) {
            uint256 nextLength = (current.length + 1) / 2;
            bytes32[] memory next = new bytes32[](nextLength);

            for (uint256 i = 0; i < current.length; i += 2) {
                if (i + 1 < current.length) {
                    next[i / 2] = keccak256(abi.encodePacked(current[i], current[i + 1]));
                } else {
                    next[i / 2] = keccak256(abi.encodePacked(current[i], current[i]));
                }
            }

            current = next;
        }

        return current[0];
    }
}