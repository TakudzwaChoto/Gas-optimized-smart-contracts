// SPDX-License-Identifier: MIT
/**
/**

╔════════════════════════════════════════════════════════════════════════════════════════════════════════════╗
║                                                                                                            ║
║  // ==================================== DIGITAL CONTRACT SEAL =========================================   ║
║                                                                                                            ║
║    ██╗  ██╗██╗   ██╗██████╗ ██████╗  ██████╗ ██╗     ███████╗██████╗  ██████╗ ███████╗██████╗              ║
║    ██║  ██║╚██╗ ██╔╝██╔══██╗██╔══██╗██    ██ ██║     ██╔════╝██╔══██╗██╔════╝ ██╔════╝██╔══██╗             ║
║    ███████║ ╚████╔╝ ██   ██╔██████╔╝██    ██ ██║     █████╗  ██║  ██║██║  ███╗█████╗  ██████╔╝             ║
║    ██╔══██║  ╚██╔╝  ██╔══██═██╔══██╗██    ██ ██║     ██╔══╝  ██║  ██║██║   ██║██╔══╝  ██╔══██╗             ║
║    ██║  ██║   ██║   ██║████ ██   ██║██    ██ ██║████ ███████ ███╗███ ███╔╝╚██████╔╝███████╗██║  ██║        ║
║    ╚═╝  ╚═╝   ╚═╝   ╚═╝     ╚═╝  ╚═╝ ██████    ╚══════╝╚══════╝╚═════╝  ╚═════╝ ╚══════╝╚═╝  ╚═╝           ║
║                                                                                                            ║
║  // ======================================= SIGNED & HASHED =============================================  ║
║                                                                                                            ║
╚════════════════════════════════════════════════════════════════════════════════════════════════════════════╝  

 * HydroLedger presents a hybrid RWA-NFT tokenization model that combines the strengths of both fungible and non-fungible tokens
 * for secure, liquid water asset management.
 * DSM (Dynamic Segmentation Mapping) integrated for gas optimization and temporal data management.
 */
pragma solidity ^0.8.20;

// HydroToken interface
interface HydroToken {
    function balanceOf(address account) external view returns (uint256);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

// DSM Library for Water Rights Optimization
library WaterRightsDSM {
    // Temporal segmentation constants
    uint32 constant public ACTIVE_LEASE_WINDOW = 30 days;
    uint32 constant public ARCHIVE_THRESHOLD = 365 days;
    uint16 constant public BATCH_SIZE = 20;
    
    // Optimized water rights data structure
    struct OptimizedWaterRight {
        uint32 leaseEndTime;     // 4 bytes (sufficient until 2106)
        uint16 usageCount;       // 2 bytes (max 65,535 uses)
        uint8 status;           // 1 byte status flags
        bytes32 dataHash;       // 32 bytes IPFS reference
    }
    
    // DSM Segment for temporal organization
    struct TemporalSegment {
        uint32 startTime;
        uint32 endTime;
        uint16 activeLeases;
        uint16 totalTransfers;
        bool active;
    }
    
    // DSM Classification algorithm
    function classifyWaterRight(uint32 leaseEndTime, uint16 usageCount) internal view returns (uint8) {
        uint32 currentTime = uint32(block.timestamp);
        
        if (leaseEndTime > currentTime && leaseEndTime < currentTime + ACTIVE_LEASE_WINDOW) {
            return 1; // Active lease - high priority
        } else if (usageCount > 100) {
            return 2; // High usage - optimize storage
        } else if (leaseEndTime < currentTime - ARCHIVE_THRESHOLD) {
            return 3; // Archive candidate
        }
        return 0; // Standard
    }
    
    // Gas-aware execution decision
    function shouldProcessImmediate(uint256 gasPrice, uint8 rightType) internal pure returns (bool) {
        if (gasPrice > 40 gwei && rightType == 0) {
            return false; // Defer standard rights during high gas
        }
        return true;
    }
}

// Simplified Context implementation
abstract contract Context {
    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }

    function _msgData() internal view virtual returns (bytes calldata) {
        return msg.data;
    }
}

// Simplified Ownable without separate Context
abstract contract Ownable {
    address private _owner;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor(address initialOwner) {
        _transferOwnership(initialOwner);
    }

    modifier onlyOwner() {
        _checkOwner();
        _;
    }

    function owner() public view virtual returns (address) {
        return _owner;
    }

    function _checkOwner() internal view virtual {
        require(owner() == msg.sender, "Ownable: caller is not the owner");
    }

    function _transferOwnership(address newOwner) internal virtual {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}

// Simplified ERC721 without Context inheritance
abstract contract ERC721 {
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);

    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _balances;
    mapping(uint256 => address) private _tokenApprovals;
    mapping(address => mapping(address => bool)) private _operatorApprovals;

    string private _name;
    string private _symbol;

    constructor(string memory name_, string memory symbol_) {
        _name = name_;
        _symbol = symbol_;
    }

    function balanceOf(address owner) public view virtual returns (uint256) {
        require(owner != address(0), "ERC721: address zero is not a valid owner");
        return _balances[owner];
    }

    function ownerOf(uint256 tokenId) public view virtual returns (address) {
        address owner = _owners[tokenId];
        require(owner != address(0), "ERC721: invalid token ID");
        return owner;
    }

    function _exists(uint256 tokenId) internal view virtual returns (bool) {
        return _owners[tokenId] != address(0);
    }

    function _safeMint(address to, uint256 tokenId) internal virtual {
        _mint(to, tokenId);
    }

    function _mint(address to, uint256 tokenId) internal virtual {
        require(to != address(0), "ERC721: mint to the zero address");
        require(!_exists(tokenId), "ERC721: token already minted");

        _beforeTokenTransfer(address(0), to, tokenId);

        _balances[to] += 1;
        _owners[tokenId] = to;

        emit Transfer(address(0), to, tokenId);
    }

    function _burn(uint256 tokenId) internal virtual {
        address owner = ownerOf(tokenId);

        _beforeTokenTransfer(owner, address(0), tokenId);

        _balances[owner] -= 1;
        delete _owners[tokenId];

        emit Transfer(owner, address(0), tokenId);
    }

    function _transfer(address from, address to, uint256 tokenId) internal virtual {
        require(ownerOf(tokenId) == from, "ERC721: transfer from incorrect owner");
        require(to != address(0), "ERC721: transfer to the zero address");

        _beforeTokenTransfer(from, to, tokenId);

        _balances[from] -= 1;
        _balances[to] += 1;
        _owners[tokenId] = to;

        emit Transfer(from, to, tokenId);
    }

    function _beforeTokenTransfer(address from, address to, uint256 tokenId) internal virtual {}

    function transferFrom(address from, address to, uint256 tokenId) public virtual {
        require(_isApprovedOrOwner(msg.sender, tokenId), "ERC721: caller is not token owner or approved");
        _transfer(from, to, tokenId);
    }

    // FIXED: Comment out unused parameter to silence warning
    function safeTransferFrom(address from, address to, uint256 tokenId, bytes memory /* data */) public virtual {
        transferFrom(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId) public virtual {
        safeTransferFrom(from, to, tokenId, "");
    }

    function _isApprovedOrOwner(address spender, uint256 tokenId) internal view virtual returns (bool) {
        address owner = ownerOf(tokenId);
        return (spender == owner);
    }

    function name() public view virtual returns (string memory) {
        return _name;
    }

    function symbol() public view virtual returns (string memory) {
        return _symbol;
    }
}

// Simplified ERC721URIStorage - FIXED: Make it properly overrideable
abstract contract ERC721URIStorage is ERC721 {
    mapping(uint256 => string) private _tokenURIs;

    function tokenURI(uint256 tokenId) public view virtual returns (string memory) {
        _requireMinted(tokenId);
        return _tokenURIs[tokenId];
    }

    function _setTokenURI(uint256 tokenId, string memory _tokenURI) internal virtual {
        _requireMinted(tokenId);
        _tokenURIs[tokenId] = _tokenURI;
    }

    function _requireMinted(uint256 tokenId) internal view virtual {
        require(_exists(tokenId), "ERC721: invalid token ID");
    }

    // FIXED: Add virtual _burn function that can be overridden
    function _burn(uint256 tokenId) internal virtual override {
        super._burn(tokenId);
        if (bytes(_tokenURIs[tokenId]).length != 0) {
            delete _tokenURIs[tokenId];
        }
    }
}

// Minimal MerkleTree for water rights
abstract contract MerkleTree {
    bytes32 public root;
    
    function addData(string memory data) internal virtual {
        // Simplified merkle tree implementation
        root = keccak256(abi.encode(data, root));
    }
    
    function verifyData(string memory data, bytes32[] memory proof) public view returns (bool) {
        bytes32 computedHash = keccak256(abi.encode(data));
        for (uint256 i = 0; i < proof.length; i++) {
            computedHash = keccak256(abi.encode(computedHash, proof[i]));
        }
        return computedHash == root;
    }
}

// Main HydroNFT Contract with DSM - FIXED VERSION
contract HydroNFT is ERC721URIStorage, Ownable, MerkleTree {
    using WaterRightsDSM for WaterRightsDSM.OptimizedWaterRight;
    
    uint256 private _nextTokenId;

    // DSM Optimized Storage Structures
    mapping(uint256 => WaterRightsDSM.OptimizedWaterRight) public waterRights;
    mapping(address => uint256[]) private _ownedTokens;
    mapping(uint256 => uint256) private _ownedTokensIndex;
    mapping(uint256 => address[]) public whitelist;
    mapping(uint256 => uint256) private _whitelistIndex;
    
    // DSM Temporal Segments
    mapping(uint8 => WaterRightsDSM.TemporalSegment) public temporalSegments;
    
    address public feeReceiver;
    uint256[] private _allTokens;
    uint256 public constant TRANSFER_FEE = 500000;
    
    uint8 public currentSegmentId;
    uint32 public lastSegmentUpdate;
    
    // FIXED: Renamed to avoid shadowing
    uint32 public totalGasSavedAmount;

    event DSMGasOptimized(address indexed user, uint256 gasSaved, uint8 operationType);
    event TemporalSegmentUpdated(uint8 segmentId, uint32 startTime, uint32 endTime);
    event BatchOperationExecuted(uint16 batchSize, uint256 gasSaved);

    constructor(address initialOwner, address _feeReceiver)
        ERC721("HydroNFT", "NFTH")
        Ownable(initialOwner)
    {
        require(initialOwner != address(0), "Invalid initial owner address");
        require(_feeReceiver != address(0), "Invalid fee receiver address");
        feeReceiver = _feeReceiver;
        
        // Initialize DSM temporal segment
        currentSegmentId = 1;
        lastSegmentUpdate = uint32(block.timestamp);
        temporalSegments[1] = WaterRightsDSM.TemporalSegment({
            startTime: uint32(block.timestamp),
            endTime: uint32(block.timestamp) + WaterRightsDSM.ACTIVE_LEASE_WINDOW,
            activeLeases: 0,
            totalTransfers: 0,
            active: true
        });
    }

    modifier hydroFee(uint256 feeAmount) {
        HydroToken hydro = HydroToken(payable(feeReceiver)); 
        require(hydro.balanceOf(msg.sender) >= feeAmount, "Insufficient HydroToken");
        bool success = hydro.transferFrom(msg.sender, owner(), feeAmount);
        require(success, "Fee transfer failed");  
        _;
    }

    // DSM Optimized Minting with Gas Tracking
    function mint(address to, string memory uri) external returns (uint256) {
        uint256 startGas = gasleft();
        uint256 tokenId = _nextTokenId++;

        // DSM: Update temporal segment
        updateTemporalSegment(uint32(block.timestamp));

        addData(uri);
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, uri);
        
        // DSM: Use optimized storage pattern
        _allTokens.push(tokenId);
        _ownedTokens[to].push(tokenId);
        _ownedTokensIndex[tokenId] = _ownedTokens[to].length - 1;
        
        // DSM: Store optimized water right data
        waterRights[tokenId] = WaterRightsDSM.OptimizedWaterRight({
            leaseEndTime: 0,
            usageCount: 0,
            status: 0,
            dataHash: keccak256(abi.encode(uri))
        });

        // DSM: Track gas savings - FIXED: use renamed variable
        uint256 gasUsed = startGas - gasleft();
        uint256 baselineGas = 150000;
        if (baselineGas > gasUsed) {
            totalGasSavedAmount += uint32(baselineGas - gasUsed);
            emit DSMGasOptimized(msg.sender, baselineGas - gasUsed, 1);
        }

        return tokenId;
    }

    // DSM Algorithm: Temporal Segment Management
    function updateTemporalSegment(uint32 currentTime) internal {
        WaterRightsDSM.TemporalSegment storage currentSegment = temporalSegments[currentSegmentId];
        
        if (currentTime > currentSegment.endTime) {
            currentSegment.active = false;
            currentSegmentId++;
            
            temporalSegments[currentSegmentId] = WaterRightsDSM.TemporalSegment({
                startTime: currentSegment.endTime + 1,
                endTime: currentSegment.endTime + 1 + WaterRightsDSM.ACTIVE_LEASE_WINDOW,
                activeLeases: 0,
                totalTransfers: 0,
                active: true
            });
            
            lastSegmentUpdate = currentTime;
            emit TemporalSegmentUpdated(currentSegmentId, 
                temporalSegments[currentSegmentId].startTime, 
                temporalSegments[currentSegmentId].endTime);
        }
    }

    // DSM Optimized Burning - FIXED: Single inheritance override
    function _burn(uint256 tokenId) internal virtual override {
        uint256 startGas = gasleft();
        address owner = ownerOf(tokenId);
        
        // Call parent _burn which will handle ERC721 and URI storage
        super._burn(tokenId);

        // DSM: Optimized removal from owner's list
        uint256[] storage ownerTokens = _ownedTokens[owner];
        uint256 index = _ownedTokensIndex[tokenId];
        
        if (index < ownerTokens.length - 1) {
            ownerTokens[index] = ownerTokens[ownerTokens.length - 1];
            _ownedTokensIndex[ownerTokens[index]] = index;
        }
        ownerTokens.pop();

        // DSM: Clean up water rights data
        delete waterRights[tokenId];

        // Track gas savings - FIXED: use renamed variable
        uint256 gasUsed = startGas - gasleft();
        uint256 baselineGas = 80000;
        if (baselineGas > gasUsed) {
            totalGasSavedAmount += uint32(baselineGas - gasUsed);
            emit DSMGasOptimized(owner, baselineGas - gasUsed, 2);
        }
    }

    function updateTokenURI(uint256 tokenId, string memory newUri) external onlyOwner {
        require(_exists(tokenId), "Token does not exist");
        _setTokenURI(tokenId, newUri);
        waterRights[tokenId].dataHash = keccak256(abi.encode(newUri));
    }

    // DSM Optimized Leasing
    function leaseTo(address lessee, uint256 tokenId, uint256 durationInSeconds) external {
        require(ownerOf(tokenId) == msg.sender, "Not the owner");
        
        uint32 leaseEndTime = uint32(block.timestamp + durationInSeconds);
        waterRights[tokenId].leaseEndTime = leaseEndTime;
        waterRights[tokenId].usageCount++;
        
        temporalSegments[currentSegmentId].activeLeases++;
        _transfer(msg.sender, lessee, tokenId);
    }

    // DSM Gas-Optimized Transfer Functions
    function safeTransferFrom(
        address from,
        address to,
        uint256 tokenId,
        bytes memory data
    ) public virtual override hydroFee(TRANSFER_FEE) {
        uint256 startGas = gasleft();
        
        require(waterRights[tokenId].leaseEndTime < block.timestamp, "Lease active");
        
        uint8 rightType = WaterRightsDSM.classifyWaterRight(
            waterRights[tokenId].leaseEndTime, 
            waterRights[tokenId].usageCount
        );
        
        require(WaterRightsDSM.shouldProcessImmediate(tx.gasprice, rightType), 
            "Deferred due to high gas prices");
        
        super.safeTransferFrom(from, to, tokenId, data);
        
        waterRights[tokenId].usageCount++;
        temporalSegments[currentSegmentId].totalTransfers++;
        
        uint256 gasUsed = startGas - gasleft();
        uint256 baselineGas = 90000;
        if (baselineGas > gasUsed) {
            // FIXED: use renamed variable
            totalGasSavedAmount += uint32(baselineGas - gasUsed);
            emit DSMGasOptimized(msg.sender, baselineGas - gasUsed, 3);
        }
    }

    function transferFrom(
        address from,
        address to,
        uint256 tokenId
    ) public virtual override hydroFee(TRANSFER_FEE) {
        require(waterRights[tokenId].leaseEndTime < block.timestamp, "Lease active");
        super.transferFrom(from, to, tokenId);
        waterRights[tokenId].usageCount++;
        temporalSegments[currentSegmentId].totalTransfers++;
    }

    function isLeased(uint256 tokenId) external view returns (bool) {
        return waterRights[tokenId].leaseEndTime > block.timestamp;
    }

    function getLeaseEndTime(uint256 tokenId) external view returns (uint256) {
        return waterRights[tokenId].leaseEndTime;
    }

    function tokenOfOwnerByIndex(address owner, uint256 index) public view returns (uint256) {
        require(index < _ownedTokens[owner].length, "owner index out of bounds");
        return _ownedTokens[owner][index];
    }

    function tokenByIndex(uint256 index) public view returns (uint256) {
        require(index < _allTokens.length, "global index out of bounds");
        return _allTokens[index];
    }

    // DSM Optimized Whitelist Management
    function addToWhitelist(uint256 tokenId, address user) external {
        require(ownerOf(tokenId) == msg.sender, "Not the NFT owner");
        require(user != address(0), "Invalid address");
        
        require(_whitelistIndex[uint256(keccak256(abi.encode(tokenId, user)))] == 0, 
            "Already whitelisted");
        
        whitelist[tokenId].push(user);
        _whitelistIndex[uint256(keccak256(abi.encode(tokenId, user)))] = whitelist[tokenId].length;
    }

    function removeFromWhitelist(uint256 tokenId, address user) external {
        require(ownerOf(tokenId) == msg.sender, "Not the NFT owner");
        
        uint256 indexKey = uint256(keccak256(abi.encode(tokenId, user)));
        uint256 index = _whitelistIndex[indexKey];
        
        require(index > 0, "Not whitelisted");
        
        uint256 lastIndex = whitelist[tokenId].length - 1;
        if (index <= lastIndex) {
            address lastUser = whitelist[tokenId][lastIndex];
            whitelist[tokenId][index - 1] = lastUser;
            _whitelistIndex[uint256(keccak256(abi.encode(tokenId, lastUser)))] = index;
        }
        
        whitelist[tokenId].pop();
        delete _whitelistIndex[indexKey];
    }

    function isWhitelisted(uint256 tokenId, address user) external view returns (bool) {
        return _whitelistIndex[uint256(keccak256(abi.encode(tokenId, user)))] > 0;
    }

    // DSM Batch Operations
    function batchAddToWhitelist(uint256 tokenId, address[] calldata users) external {
        require(ownerOf(tokenId) == msg.sender, "Not the NFT owner");
        require(users.length <= WaterRightsDSM.BATCH_SIZE, "Batch size exceeded");
        
        uint256 startGas = gasleft();
        
        for (uint256 i = 0; i < users.length; i++) {
            if (_whitelistIndex[uint256(keccak256(abi.encode(tokenId, users[i])))] == 0) {
                whitelist[tokenId].push(users[i]);
                _whitelistIndex[uint256(keccak256(abi.encode(tokenId, users[i])))] = whitelist[tokenId].length;
            }
        }
        
        uint256 gasUsed = startGas - gasleft();
        uint256 individualGas = users.length * 45000;
        if (individualGas > gasUsed) {
            emit BatchOperationExecuted(uint16(users.length), individualGas - gasUsed);
        }
    }

    // DSM Performance Analytics - FIXED: parameter name changed
    function getDSMPerformance() external view returns (
        uint32 gasSaved,  // Changed parameter name
        uint8 activeSegmentId,
        uint16 activeLeases,
        uint16 totalTransfers
    ) {
        WaterRightsDSM.TemporalSegment storage segment = temporalSegments[currentSegmentId];
        return (totalGasSavedAmount, currentSegmentId, segment.activeLeases, segment.totalTransfers);
    }

    function getWaterRightInfo(uint256 tokenId) external view returns (
        uint32 leaseEndTime,
        uint16 usageCount,
        uint8 status,
        bytes32 dataHash
    ) {
        WaterRightsDSM.OptimizedWaterRight storage right = waterRights[tokenId];
        return (right.leaseEndTime, right.usageCount, right.status, right.dataHash);
    }

    // Override required functions - FIXED: Single inheritance
    function tokenURI(uint256 tokenId) 
        public 
        view 
        virtual 
        override 
        returns (string memory) 
    {
        return super.tokenURI(tokenId);
    }

    // FIXED: Add supportsInterface function for proper ERC721 compliance
    function supportsInterface(bytes4 interfaceId) 
        public 
        view 
        virtual 
        returns (bool) 
    {
        return 
            interfaceId == 0x01ffc9a7 || // ERC165
            interfaceId == 0x80ac58cd || // ERC721
            interfaceId == 0x5b5e139f;   // ERC721Metadata
    }
}