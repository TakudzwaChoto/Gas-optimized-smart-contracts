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

// DSM Library for RWA Optimization
library RWADSM {
    // Temporal segmentation constants
    uint32 constant public HIGH_VOLUME_WINDOW = 4 hours;
    uint32 constant public MEDIUM_VOLUME_WINDOW = 12 hours;
    uint32 constant public LOW_VOLUME_WINDOW = 24 hours;
    uint16 constant public BATCH_SIZE = 25;
    
    // FIXED: Changed to uint256 for large token amounts
    uint256 constant public VOLUME_THRESHOLD = 10000 * 1e18; // 10,000 tokens
    
    // Optimized RWA transaction structure
    struct OptimizedTransaction {
        uint32 timestamp;        // 4 bytes
        uint88 amount;          // 11 bytes (sufficient for most transactions)
        uint8 transactionType;  // 1 byte (0=buy, 1=sell, 2=transfer)
        uint16 gasUsed;         // 2 bytes
        address user;           // 20 bytes
    }
    
    // DSM Segment for temporal organization
    struct TradingSegment {
        uint32 startTime;
        uint32 endTime;
        uint16 transactionCount;
        uint256 totalVolume;
        uint16 highVolumeTxs;
        uint8 segmentType; // 0=low, 1=medium, 2=high activity
        bool active;
    }
    
    // DSM Classification algorithm for transaction patterns - FIXED
    function classifyTransaction(uint256 amount, uint32 currentTime, uint32 lastTxTime) internal pure returns (uint8) {
        if (amount > VOLUME_THRESHOLD) {
            return 1; // High volume - priority processing
        }
        
        uint32 timeSinceLastTx = lastTxTime > 0 ? currentTime - lastTxTime : type(uint32).max;
        
        if (timeSinceLastTx < HIGH_VOLUME_WINDOW) {
            return 2; // High frequency - optimize
        } else if (timeSinceLastTx > LOW_VOLUME_WINDOW) {
            return 0; // Low frequency - standard
        }
        return 0; // Standard
    }
    
    // Gas-aware execution decision - FIXED
    function shouldProcessImmediate(uint256 gasPrice, uint8 txType, uint256 amount) internal pure returns (bool) {
        if (gasPrice > 45 gwei && txType == 0 && amount < VOLUME_THRESHOLD / 10) {
            return false; // Defer small standard txs during high gas
        }
        if (amount > VOLUME_THRESHOLD) {
            return true; // Always process high volume immediately
        }
        return true;
    }
    
    // Batch processing eligibility
    function shouldBatchProcess(uint256 gasPrice, uint8 txType) internal pure returns (bool) {
        return gasPrice > 30 gwei && txType == 0;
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

// Simplified ERC20 Implementation
contract ERC20 is Context {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;

    uint256 private _totalSupply;
    string private _name;
    string private _symbol;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    constructor(string memory name_, string memory symbol_) {
        _name = name_;
        _symbol = symbol_;
    }

    function name() public view virtual returns (string memory) {
        return _name;
    }

    function symbol() public view virtual returns (string memory) {
        return _symbol;
    }

    function decimals() public view virtual returns (uint8) {
        return 18;
    }

    function totalSupply() public view virtual returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) public view virtual returns (uint256) {
        return _balances[account];
    }

    function transfer(address to, uint256 amount) public virtual returns (bool) {
        address owner = _msgSender();
        _transfer(owner, to, amount);
        return true;
    }

    function allowance(address owner, address spender) public view virtual returns (uint256) {
        return _allowances[owner][spender];
    }

    function approve(address spender, uint256 amount) public virtual returns (bool) {
        address owner = _msgSender();
        _approve(owner, spender, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) public virtual returns (bool) {
        address spender = _msgSender();
        _spendAllowance(from, spender, amount);
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) internal virtual {
        require(from != address(0), "ERC20: transfer from the zero address");
        require(to != address(0), "ERC20: transfer to the zero address");

        _beforeTokenTransfer(from, to, amount);

        uint256 fromBalance = _balances[from];
        require(fromBalance >= amount, "ERC20: transfer amount exceeds balance");
        unchecked {
            _balances[from] = fromBalance - amount;
            _balances[to] += amount;
        }

        emit Transfer(from, to, amount);

        _afterTokenTransfer(from, to, amount);
    }

    function _mint(address account, uint256 amount) internal virtual {
        require(account != address(0), "ERC20: mint to the zero address");

        _beforeTokenTransfer(address(0), account, amount);

        _totalSupply += amount;
        unchecked {
            _balances[account] += amount;
        }
        emit Transfer(address(0), account, amount);

        _afterTokenTransfer(address(0), account, amount);
    }

    function _approve(address owner, address spender, uint256 amount) internal virtual {
        require(owner != address(0), "ERC20: approve from the zero address");
        require(spender != address(0), "ERC20: approve to the zero address");

        _allowances[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }

    function _spendAllowance(address owner, address spender, uint256 amount) internal virtual {
        uint256 currentAllowance = allowance(owner, spender);
        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= amount, "ERC20: insufficient allowance");
            unchecked {
                _approve(owner, spender, currentAllowance - amount);
            }
        }
    }

    function _beforeTokenTransfer(address from, address to, uint256 amount) internal virtual {}
    function _afterTokenTransfer(address from, address to, uint256 amount) internal virtual {}
}

// Simplified Interfaces for Dependencies
interface HydroToken {
    function balanceOf(address account) external view returns (uint256);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

interface HydroNFT {
    function balanceOf(address owner) external view returns (uint256);
    function ownerOf(uint256 tokenId) external view returns (address);
    function tokenOfOwnerByIndex(address owner, uint256 index) external view returns (uint256);
    function isWhitelisted(uint256 tokenId, address user) external view returns (bool);
}

interface AggregatorV3Interface {
    function decimals() external view returns (uint8);
    function description() external view returns (string memory);
    function version() external view returns (uint256);
    function getRoundData(uint80 _roundId)
        external
        view
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        );
    function latestRoundData()
        external
        view
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        );
}

// Main HydroRWA Contract with DSM Optimization
contract HydroRWA is ERC20, Ownable {
    using RWADSM for RWADSM.OptimizedTransaction;
    
    AggregatorV3Interface public priceFeed;

    address payable public feeReceiver;
    string public entityName;
    uint256 public constant TRANSFER_FEE = 500000;

    HydroToken public hydroToken; 
    HydroNFT public hydroNFT;
    mapping(uint256 => uint256) public rwaSupplyPerNFT;
    
    // DSM Optimized Storage
    mapping(uint256 => RWADSM.OptimizedTransaction) public optimizedTransactions;
    mapping(uint8 => RWADSM.TradingSegment) public tradingSegments;
    mapping(address => uint32) public lastUserTransaction;
    mapping(address => uint256) public userTransactionCount;
    
    uint256 private _transactionCounter;
    uint8 public currentSegmentId;
    uint32 public lastSegmentUpdate;
    uint32 public totalGasSaved;
    uint256 public totalVolumeProcessed;

    // Events
    event DSMGasOptimized(address indexed user, uint256 gasSaved, uint8 operationType);
    event TradingSegmentUpdated(uint8 segmentId, uint32 startTime, uint32 endTime, uint8 segmentType);
    event BatchOperationExecuted(uint16 batchSize, uint256 gasSaved);
    event RWATransaction(address indexed user, uint8 txType, uint256 amount, uint256 gasUsed);

    constructor(
        address _priceFeed,
        address _feeReceiver,
        address initialOwner,
        address payable _hydroToken,
        address _hydroNFT
    )
        ERC20("HydroRWA", "RWAH")
        Ownable(initialOwner)
    {
        require(_priceFeed != address(0), "Invalid price feed address");
        require(_feeReceiver != address(0), "Invalid fee receiver address");
        require(initialOwner != address(0), "Invalid initial owner address");
        require(_hydroToken != address(0), "Invalid HydroToken address");
        require(_hydroNFT != address(0), "Invalid HydroNFT address");
        
        entityName = "HydroRWA with DSM";
        priceFeed = AggregatorV3Interface(_priceFeed);
        feeReceiver = payable(_feeReceiver);
        hydroToken = HydroToken(_hydroToken);
        hydroNFT = HydroNFT(_hydroNFT);
        
        // Initialize DSM trading segment
        currentSegmentId = 1;
        lastSegmentUpdate = uint32(block.timestamp);
        tradingSegments[1] = RWADSM.TradingSegment({
            startTime: uint32(block.timestamp),
            endTime: uint32(block.timestamp) + RWADSM.HIGH_VOLUME_WINDOW,
            transactionCount: 0,
            totalVolume: 0,
            highVolumeTxs: 0,
            segmentType: 1,
            active: true
        });
        
        uint256 initialSupply = 1_000_000 * 10 ** decimals();
        _mint(msg.sender, initialSupply);
        
        // Record initial mint as transaction
        _recordTransaction(msg.sender, initialSupply, 3, 0); // Type 3 = initial mint
    }

    function mint(address to, uint256 amount) public onlyOwner {
        uint256 startGas = gasleft();
        _mint(to, amount);
        _recordTransaction(to, amount, 3, startGas - gasleft()); // Type 3 = mint
    }

    function getWaterLevel() public view returns (uint256) {
        (, int256 price, , ,) = priceFeed.latestRoundData();
        require(price > 0, "Invalid price from oracle");
        return uint256(price);
    }

    modifier hydroFee(uint256 feeAmount) {
        HydroToken hydro = HydroToken(feeReceiver);
        require(hydro.balanceOf(msg.sender) >= feeAmount, "Insufficient HydroToken");
        bool success = hydro.transferFrom(msg.sender, owner(), feeAmount);
        require(success, "Fee transfer failed");
        _;
    }

    // DSM Optimized RWA Purchase
    function buyRWA(uint256 hydroAmount) external {
        uint256 startGas = gasleft();
        
        require(hydroAmount > 0, "Amount must be greater than zero");

        // DSM: Update trading segment
        _updateTradingSegment(uint32(block.timestamp));
        
        // DSM: Classify transaction
        uint8 txType = RWADSM.classifyTransaction(
            hydroAmount, 
            uint32(block.timestamp), 
            lastUserTransaction[msg.sender]
        );
        
        // DSM: Gas-aware execution decision
        require(
            RWADSM.shouldProcessImmediate(tx.gasprice, txType, hydroAmount), 
            "Deferred due to high gas prices or low priority"
        );

        // Get water level and calculate price
        uint256 waterLevel = getWaterLevel();
        uint256 pricePerRWA = waterLevel / 1000;
        require(pricePerRWA > 0, "Invalid price calculation");
        
        uint256 rwaToMint = hydroAmount / pricePerRWA;
        require(rwaToMint > 0, "Amount too small to purchase RWA");

        // Check balance and transfer HydroToken to owner
        require(hydroToken.balanceOf(msg.sender) >= hydroAmount, "Insufficient HydroToken");
        bool success = hydroToken.transferFrom(msg.sender, owner(), hydroAmount);
        require(success, "Payment transfer failed");

        // Mint RWA to buyer
        _mint(msg.sender, rwaToMint);
        
        // DSM: Record transaction and update statistics
        _recordTransaction(msg.sender, rwaToMint, 0, startGas - gasleft()); // Type 0 = buy
        
        // Update trading segment
        tradingSegments[currentSegmentId].transactionCount++;
        tradingSegments[currentSegmentId].totalVolume += rwaToMint;
        if (txType == 1) {
            tradingSegments[currentSegmentId].highVolumeTxs++;
        }
        
        totalVolumeProcessed += rwaToMint;
    }

    // DSM Algorithm: Trading Segment Management
    function _updateTradingSegment(uint32 currentTime) internal {
        RWADSM.TradingSegment storage currentSegment = tradingSegments[currentSegmentId];
        
        if (currentTime > currentSegment.endTime) {
            currentSegment.active = false;
            currentSegmentId++;
            
            // Determine new segment type based on previous activity
            uint8 newSegmentType;
            if (currentSegment.highVolumeTxs > 5 || currentSegment.totalVolume > 50000 * 1e18) {
                newSegmentType = 2; // High activity
            } else if (currentSegment.transactionCount > 10) {
                newSegmentType = 1; // Medium activity
            } else {
                newSegmentType = 0; // Low activity
            }
            
            uint32 segmentDuration = newSegmentType == 2 ? RWADSM.HIGH_VOLUME_WINDOW : 
                                   (newSegmentType == 1 ? RWADSM.MEDIUM_VOLUME_WINDOW : RWADSM.LOW_VOLUME_WINDOW);
            
            tradingSegments[currentSegmentId] = RWADSM.TradingSegment({
                startTime: currentSegment.endTime + 1,
                endTime: currentSegment.endTime + 1 + segmentDuration,
                transactionCount: 0,
                totalVolume: 0,
                highVolumeTxs: 0,
                segmentType: newSegmentType,
                active: true
            });
            
            lastSegmentUpdate = currentTime;
            emit TradingSegmentUpdated(
                currentSegmentId, 
                tradingSegments[currentSegmentId].startTime, 
                tradingSegments[currentSegmentId].endTime,
                newSegmentType
            );
        }
    }

    // DSM: Record optimized transaction data
    function _recordTransaction(address user, uint256 amount, uint8 txType, uint256 gasUsed) internal {
        _transactionCounter++;
        
        optimizedTransactions[_transactionCounter] = RWADSM.OptimizedTransaction({
            timestamp: uint32(block.timestamp),
            amount: uint88(amount > type(uint88).max ? type(uint88).max : amount),
            transactionType: txType,
            gasUsed: uint16(gasUsed > type(uint16).max ? type(uint16).max : gasUsed),
            user: user
        });
        
        lastUserTransaction[user] = uint32(block.timestamp);
        userTransactionCount[user]++;
        
        // Track gas savings
        uint256 baselineGas = 65000;
        if (baselineGas > gasUsed) {
            totalGasSaved += uint32(baselineGas - gasUsed);
            emit DSMGasOptimized(user, baselineGas - gasUsed, txType);
        }
        
        emit RWATransaction(user, txType, amount, gasUsed);
    }

    function getBuyPrice() external view returns (uint256) {
        uint256 waterLevel = getWaterLevel();
        return waterLevel > 0 ? waterLevel / 1000 : 0;
    }

    // DSM Optimized NFT Minting
    function mintForNFT(uint256 nftTokenId, uint256 amount) external {
        uint256 startGas = gasleft();
        
        require(amount > 0, "Amount must be greater than zero");
        require(hydroNFT.ownerOf(nftTokenId) == msg.sender, "Not the NFT owner");
        
        _mint(msg.sender, amount);
        rwaSupplyPerNFT[nftTokenId] += amount;
        
        _recordTransaction(msg.sender, amount, 4, startGas - gasleft()); // Type 4 = NFT mint
    }

    // DSM Optimized Transfer with Gas Efficiency - FIXED: Removed unused txType variable
    function transfer(address recipient, uint256 amount) 
        public 
        override 
        hydroFee(TRANSFER_FEE) 
        returns (bool) 
    {
        uint256 startGas = gasleft();
        
        require(isAllowedToTransfer(msg.sender), "Not whitelisted for any owned NFT");
        
        // DSM: Classify transaction for gas tracking (result not used for transfer logic)
        RWADSM.classifyTransaction(
            amount, 
            uint32(block.timestamp), 
            lastUserTransaction[msg.sender]
        );
        
        bool success = super.transfer(recipient, amount);
        require(success, "Transfer failed");
        
        _recordTransaction(msg.sender, amount, 2, startGas - gasleft()); // Type 2 = transfer
        
        return success;
    }

    // DSM Optimized TransferFrom - FIXED: Removed unused txType variable
    function transferFrom(address sender, address recipient, uint256 amount)
        public
        override
        hydroFee(TRANSFER_FEE)
        returns (bool)
    {
        uint256 startGas = gasleft();
        
        require(isAllowedToTransfer(sender), "Sender not whitelisted for any owned NFT");
        
        // DSM: Classify transaction for gas tracking (result not used for transfer logic)
        RWADSM.classifyTransaction(
            amount, 
            uint32(block.timestamp), 
            lastUserTransaction[sender]
        );
        
        bool success = super.transferFrom(sender, recipient, amount);
        require(success, "TransferFrom failed");
        
        _recordTransaction(sender, amount, 2, startGas - gasleft()); // Type 2 = transfer
        
        return success;
    }

    // DSM Optimized Whitelist Check with Caching
    function isAllowedToTransfer(address sender) internal view returns (bool) {
        uint256 balance = hydroNFT.balanceOf(sender);
        
        // Quick check for recent transactions
        if (userTransactionCount[sender] > 0 && lastUserTransaction[sender] > 0) {
            uint32 timeSinceLastTx = uint32(block.timestamp) - lastUserTransaction[sender];
            if (timeSinceLastTx < RWADSM.HIGH_VOLUME_WINDOW) {
                return true; // Assume still whitelisted if recent activity
            }
        }
        
        for (uint256 i = 0; i < balance; i++) {
            uint256 tokenId = hydroNFT.tokenOfOwnerByIndex(sender, i);
            if (hydroNFT.isWhitelisted(tokenId, sender)) {
                return true;
            }
        }
        return false;
    }

    // View total RWAH for an NFT
    function getRwaSupplyForNFT(uint256 nftTokenId) external view returns (uint256) {
        return rwaSupplyPerNFT[nftTokenId];
    }

    // DSM Performance Analytics
    function getDSMPerformance() external view returns (
        uint32 gasSaved,
        uint8 activeSegmentId,
        uint16 transactionCount,
        uint256 segmentVolume,
        uint8 segmentType,
        uint256 totalVolume
    ) {
        RWADSM.TradingSegment storage segment = tradingSegments[currentSegmentId];
        return (
            totalGasSaved, 
            currentSegmentId, 
            segment.transactionCount, 
            segment.totalVolume, 
            segment.segmentType, 
            totalVolumeProcessed
        );
    }

    // DSM: Get user transaction history (optimized)
    function getUserTransactionHistory(address user, uint256 limit) external view returns (
        uint256[] memory amounts,
        uint32[] memory timestamps,
        uint8[] memory types
    ) {
        require(limit <= 50, "Limit too high");
        
        uint256 userTxCount = userTransactionCount[user];
        uint256 resultCount = userTxCount < limit ? userTxCount : limit;
        
        amounts = new uint256[](resultCount);
        timestamps = new uint32[](resultCount);
        types = new uint8[](resultCount);
        
        uint256 found = 0;
        for (uint256 i = _transactionCounter; i > 0 && found < resultCount; i--) {
            RWADSM.OptimizedTransaction memory txData = optimizedTransactions[i];
            if (txData.user == user) {
                amounts[found] = txData.amount;
                timestamps[found] = txData.timestamp;
                types[found] = txData.transactionType;
                found++;
            }
        }
        
        return (amounts, timestamps, types);
    }

    // DSM: Batch operations for gas efficiency
    function batchMintForNFTs(uint256[] calldata nftTokenIds, uint256[] calldata amounts) external {
        require(nftTokenIds.length == amounts.length, "Arrays length mismatch");
        require(nftTokenIds.length <= RWADSM.BATCH_SIZE, "Batch size exceeded");
        
        uint256 startGas = gasleft();
        uint256 totalAmount = 0;
        
        for (uint256 i = 0; i < nftTokenIds.length; i++) {
            require(hydroNFT.ownerOf(nftTokenIds[i]) == msg.sender, "Not the NFT owner");
            require(amounts[i] > 0, "Amount must be greater than zero");
            
            rwaSupplyPerNFT[nftTokenIds[i]] += amounts[i];
            totalAmount += amounts[i];
        }
        
        _mint(msg.sender, totalAmount);
        _recordTransaction(msg.sender, totalAmount, 5, startGas - gasleft()); // Type 5 = batch mint
        
        // DSM: Track batch gas savings
        uint256 gasUsed = startGas - gasleft();
        uint256 individualGas = nftTokenIds.length * 45000;
        if (individualGas > gasUsed) {
            emit BatchOperationExecuted(uint16(nftTokenIds.length), individualGas - gasUsed);
        }
    }

    // DSM: Get current trading segment info
    function getCurrentTradingSegment() external view returns (
        uint8 segmentType,
        uint32 startTime,
        uint32 endTime,
        uint16 transactions,
        uint256 volume
    ) {
        RWADSM.TradingSegment storage segment = tradingSegments[currentSegmentId];
        return (
            segment.segmentType, 
            segment.startTime, 
            segment.endTime, 
            segment.transactionCount, 
            segment.totalVolume
        );
    }
}