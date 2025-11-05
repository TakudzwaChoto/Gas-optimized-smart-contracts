// SPDX-License-Identifier: MIT
/**
/**

╔════════════════════════════════════════════════════════════════════════════════════════════════════════════╗
║                                                                                                            ║
║  // ==================================== DIGITAL CONTRACT SEAL =========================================   ║
║                                                                                                            ║
║    ██╗  ██╗██╗   ██╗██████╗ ██████╗  ██████╗ ██╗     ███████╗██████╗  ██████╗ ███████╗██████╗              ║
║    ██╗  ██║╚██╗ ██╔╝██╔══██╗██╔══██╗██    ██ ██║     ██╔════╝██╔══██╗██╔════╝ ██╔════╝██╔══██╗             ║
║    ███████║ ╚████╔╝ ██   ██╔██████╔╝██    ██ ██║     █████╗  ██║  ██║██║  ███╗█████╗  ██████╔╝             ║
║    ██╔══██║  ╚██╔╝  ██╔══██═██╔══██╗██    ██ ██║     ██╔══╝  ██║  ██║██║   ██║██╔══╝  ██╔══██╗             ║
║    ██║  ██║   ██║   ██║████ ██   ██║██    ██ ██║████ ███████ ███╗███ ███╔╝╚██████╔╝███████╗██║  ██║        ║
║    ╚═╝  ╚═╝   ╚═╝   ╚═╝     ╚═╝  ╚═╝ ██████    ╚══════╝╚══════╝╚═════╝  ╚═════╝ ╚══════╝╚═╝  ╚═╝           ║
║                                                                                                            ║
║  // ======================================= SIGNED & HASHED =============================================  ║
║                                                                                                            ║
╚════════════════════════════════════════════════════════════════════════════════════════════════════════════╝  
 */
pragma solidity ^0.8.20;

// DSM Library
library TokenDSM {
    uint32 constant HIGH_VOLUME_WINDOW = 2 hours;
    uint16 constant BATCH_SIZE = 20;
    uint256 constant GAS_OPTIMIZATION_THRESHOLD = 40000000000;
    
    struct OptimizedTransaction {
        uint32 timestamp;
        uint88 amount;
        uint8 transactionType;
        uint16 gasUsed;
        address user;
    }
    
    struct TradingSegment {
        uint32 startTime;
        uint32 endTime;
        uint16 transactionCount;
        uint256 totalVolume;
        bool active;
    }
    
    function classifyTransaction(uint256 amount, uint32 currentTime, uint32 lastTxTime, uint256 gasPrice) internal pure returns (uint8) {
        if (amount > 5000 * 1e18) return 1;
        if (gasPrice > GAS_OPTIMIZATION_THRESHOLD) return 2;
        uint32 timeSinceLastTx = lastTxTime > 0 ? currentTime - lastTxTime : type(uint32).max;
        if (timeSinceLastTx < HIGH_VOLUME_WINDOW) return 3;
        return 0;
    }
}

// Staking Library
library StakingLib {
    function calculateReward(uint256 staked, uint256 totalStaked, uint256 totalRewards) internal pure returns (uint256) {
        return (staked * totalRewards) / totalStaked;
    }
    
    function updateStakerArray(address[] storage stakers, mapping(address => uint256) storage index, address user, bool add) internal {
        if (add) {
            stakers.push(user);
            index[user] = stakers.length - 1;
        } else {
            uint256 idx = index[user];
            address last = stakers[stakers.length - 1];
            stakers[idx] = last;
            index[last] = idx;
            stakers.pop();
            delete index[user];
        }
    }
}

// Optimized ERC20
contract ERC20 {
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

    function name() public view returns (string memory) { return _name; }
    function symbol() public view returns (string memory) { return _symbol; }
    function decimals() public pure returns (uint8) { return 18; }
    function totalSupply() public view returns (uint256) { return _totalSupply; }
    function balanceOf(address account) public view returns (uint256) { return _balances[account]; }

    function transfer(address to, uint256 amount) public returns (bool) {
        address owner = msg.sender;
        _transfer(owner, to, amount);
        return true;
    }

    function allowance(address owner, address spender) public view returns (uint256) {
        return _allowances[owner][spender];
    }

    function approve(address spender, uint256 amount) public returns (bool) {
        address owner = msg.sender;
        _approve(owner, spender, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) public returns (bool) {
        address spender = msg.sender;
        _spendAllowance(from, spender, amount);
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) internal virtual {
        require(from != address(0) && to != address(0), "Invalid address");
        uint256 fromBalance = _balances[from];
        require(fromBalance >= amount, "Insufficient balance");
        unchecked {
            _balances[from] = fromBalance - amount;
            _balances[to] += amount;
        }
        emit Transfer(from, to, amount);
    }

    function _mint(address account, uint256 amount) internal virtual {
        require(account != address(0), "Mint to zero");
        _totalSupply += amount;
        unchecked { _balances[account] += amount; }
        emit Transfer(address(0), account, amount);
    }

    function _burn(address account, uint256 amount) internal virtual {
        require(account != address(0), "Burn from zero");
        uint256 accountBalance = _balances[account];
        require(accountBalance >= amount, "Burn exceeds balance");
        unchecked { _balances[account] = accountBalance - amount; }
        _totalSupply -= amount;
        emit Transfer(account, address(0), amount);
    }

    function _approve(address owner, address spender, uint256 amount) internal virtual {
        require(owner != address(0) && spender != address(0), "Invalid address");
        _allowances[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }

    function _spendAllowance(address owner, address spender, uint256 amount) internal virtual {
        uint256 currentAllowance = allowance(owner, spender);
        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= amount, "Insufficient allowance");
            unchecked { _approve(owner, spender, currentAllowance - amount); }
        }
    }
}

// Optimized Ownable
abstract contract Ownable {
    address private _owner;
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor(address initialOwner) { _transferOwnership(initialOwner); }
    modifier onlyOwner() { _checkOwner(); _; }
    function owner() public view returns (address) { return _owner; }
    function _checkOwner() internal view { require(owner() == msg.sender, "Caller not owner"); }
    function _transferOwnership(address newOwner) internal {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}

// Reentrancy Guard
abstract contract ReentrancyGuard {
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;
    uint256 private _status;
    constructor() { _status = _NOT_ENTERED; }
    modifier nonReentrant() {
        require(_status != _ENTERED, "Reentrant call");
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }
}

// External interfaces
interface IPancakeRouter {
    function factory() external pure returns (address);
    function WETH() external pure returns (address);
    function addLiquidityETH(address token, uint amountTokenDesired, uint amountTokenMin, uint amountETHMin, address to, uint deadline) external payable returns (uint amountToken, uint amountETH, uint liquidity);
}

interface IPancakeFactory {
    function createPair(address tokenA, address tokenB) external returns (address pair);
}

interface IPancakePair {
    function totalSupply() external view returns (uint256);
}

// Main HydroToken Contract - Size Optimized
contract HydroToken is ERC20, Ownable, ReentrancyGuard {
    using TokenDSM for TokenDSM.OptimizedTransaction;
    using StakingLib for address[];
    
    IPancakeRouter public pancakeRouter;
    address public uniswapV2Pair;

    mapping(address => bool) public automatedMarketMakerPairs;
    mapping(address => bool) private _isExcludedFromFees;
    mapping(address => bool) public isBuyWhitelisted;
    
    // Staking
    mapping(address => uint256) public stakedBalances; 
    uint256 public totalStaked; 
    uint256 public stakingLockPeriod = 7 days; 
    uint256 public rewardRate = 1e16; 
    uint256 public lastRewardUpdate; 
    uint256 public rewardPool; 
    mapping(address => uint256) public pendingRewards; 
    address[] public stakers; 
    mapping(address => uint256) public stakerIndex; 

    address public marketWallet;
    uint256 public constant MAX_FEE = 1000;
    uint256 public buyFees = 500;
    uint256 public sellFees = 500;

    // DSM Storage
    mapping(uint256 => TokenDSM.OptimizedTransaction) public optimizedTransactions;
    mapping(uint8 => TokenDSM.TradingSegment) public tradingSegments;
    mapping(address => uint32) public lastUserTransaction;
    
    uint256 private _transactionCounter;
    uint8 public currentSegmentId;
    uint32 public lastSegmentUpdate;
    uint32 public totalGasSaved;
    uint256 public totalVolumeProcessed;

    // Events
    event BuyWhitelistUpdated(address indexed account, bool status);
    event FeesUpdated(uint256 buyFee, uint256 sellFee);
    event LiquidityAdded(uint256 tokenAmount, uint256 bnbAmount);
    event PairCreated(address pair);
    event Staked(address indexed user, uint256 amount);
    event Unstaked(address indexed user, uint256 amount);
    event RewardsDistributed(uint256 totalRewards);
    event RewardsClaimed(address indexed user, uint256 amount);
    event DSMGasOptimized(address indexed user, uint256 gasSaved);
    event TradingSegmentUpdated(uint8 segmentId);

    bool private _addingLiquidity;
    address public daoContract;

    modifier addingLiquidity() {
        require(!_addingLiquidity, "Liquidity op");
        _addingLiquidity = true;
        _;
        _addingLiquidity = false;
    }

    modifier onlyDAO() {
        require(msg.sender == daoContract, "Only DAO");
        _;
    }

    constructor(address _pancakeRouter) ERC20("HydroToken", "USDH") Ownable(msg.sender) {
        pancakeRouter = IPancakeRouter(_pancakeRouter);
        _mint(msg.sender, 723000000 * 1e18);
        
        isBuyWhitelisted[msg.sender] = true;
        marketWallet = msg.sender;
        _isExcludedFromFees[msg.sender] = true;
        _isExcludedFromFees[address(this)] = true;
        
        // Initialize DSM
        currentSegmentId = 1;
        lastSegmentUpdate = uint32(block.timestamp);
        tradingSegments[1] = TokenDSM.TradingSegment({
            startTime: uint32(block.timestamp),
            endTime: uint32(block.timestamp) + TokenDSM.HIGH_VOLUME_WINDOW,
            transactionCount: 0,
            totalVolume: 0,
            active: true
        });
    }

    function setBuyWhitelist(address account, bool status) external onlyOwner {
        isBuyWhitelisted[account] = status;
        emit BuyWhitelistUpdated(account, status);
    }

    function setFees(uint256 _buyFees, uint256 _sellFees) external onlyOwner {
        require(_buyFees <= MAX_FEE && _sellFees <= MAX_FEE, "Fee too high");
        buyFees = _buyFees;
        sellFees = _sellFees;
        emit FeesUpdated(_buyFees, _sellFees);
    }

    function createPair() external {
        require(uniswapV2Pair == address(0), "Pair exists");
        address weth = pancakeRouter.WETH();
        address factory = pancakeRouter.factory();
        uniswapV2Pair = IPancakeFactory(factory).createPair(address(this), weth);
        automatedMarketMakerPairs[uniswapV2Pair] = true;
        _isExcludedFromFees[uniswapV2Pair] = true;
        emit PairCreated(uniswapV2Pair);
    }

    // DSM Optimized Transfer
    function _transfer(address from, address to, uint256 amount) internal override {
        uint256 startGas = gasleft();
        
        require(from != address(0) && to != address(0), "Invalid address");
        require(amount > 0, "Zero amount");

        _updateTradingSegment(uint32(block.timestamp));

        if (automatedMarketMakerPairs[from]) {
            require(isBuyWhitelisted[to], "Buyer not whitelisted");
        }

        bool takeFee = true;
        if (_isExcludedFromFees[from] || _isExcludedFromFees[to]) {
            takeFee = false;
        } else if (!automatedMarketMakerPairs[from] && !automatedMarketMakerPairs[to]) {
            takeFee = false;
        }

        if (takeFee) {
            uint256 fees = 0;
            if (automatedMarketMakerPairs[from]) {
                fees = amount * buyFees / 10000;
            } else if (automatedMarketMakerPairs[to]) {
                fees = amount * sellFees / 10000;
            }

            if (fees > 0) {
                amount = amount - fees;
                super._transfer(from, marketWallet, fees);
            }
        }

        super._transfer(from, to, amount);
        
        uint8 txType = automatedMarketMakerPairs[from] ? 1 : (automatedMarketMakerPairs[to] ? 2 : 0);
        _recordTransaction(from, amount, txType, startGas - gasleft());
    }

    // DSM Algorithm
    function _updateTradingSegment(uint32 currentTime) internal {
        TokenDSM.TradingSegment storage currentSegment = tradingSegments[currentSegmentId];
        
        if (currentTime > currentSegment.endTime) {
            currentSegment.active = false;
            currentSegmentId++;
            
            tradingSegments[currentSegmentId] = TokenDSM.TradingSegment({
                startTime: currentSegment.endTime + 1,
                endTime: currentSegment.endTime + 1 + TokenDSM.HIGH_VOLUME_WINDOW,
                transactionCount: 0,
                totalVolume: 0,
                active: true
            });
            
            lastSegmentUpdate = currentTime;
            emit TradingSegmentUpdated(currentSegmentId);
        }
    }

    function _recordTransaction(address user, uint256 amount, uint8 txType, uint256 gasUsed) internal {
        _transactionCounter++;
        
        optimizedTransactions[_transactionCounter] = TokenDSM.OptimizedTransaction({
            timestamp: uint32(block.timestamp),
            amount: uint88(amount > type(uint88).max ? type(uint88).max : amount),
            transactionType: txType,
            gasUsed: uint16(gasUsed > type(uint16).max ? type(uint16).max : gasUsed),
            user: user
        });
        
        lastUserTransaction[user] = uint32(block.timestamp);
        
        tradingSegments[currentSegmentId].transactionCount++;
        tradingSegments[currentSegmentId].totalVolume += amount;
        
        uint256 baselineGas = 45000;
        if (baselineGas > gasUsed) {
            totalGasSaved += uint32(baselineGas - gasUsed);
            emit DSMGasOptimized(user, baselineGas - gasUsed);
        }
        
        totalVolumeProcessed += amount;
    }

    // Optimized Staking
    function stake(uint256 amount) external nonReentrant {
        uint256 startGas = gasleft();
        require(amount > 0, "Amount >0");
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        require(super.transfer(address(this), amount), "Transfer failed");
        
        if (stakedBalances[msg.sender] == 0) {
            StakingLib.updateStakerArray(stakers, stakerIndex, msg.sender, true);
        }
        stakedBalances[msg.sender] += amount;
        totalStaked += amount;
        lastUserTransaction[msg.sender] = uint32(block.timestamp);
        
        _recordTransaction(msg.sender, amount, 3, startGas - gasleft());
        emit Staked(msg.sender, amount);
    }

    function unstake(uint256 amount) external nonReentrant {
        uint256 startGas = gasleft();
        require(amount > 0 && stakedBalances[msg.sender] >= amount, "Invalid amount");
        require(block.timestamp >= lastUserTransaction[msg.sender] + stakingLockPeriod, "Lock period");
        
        _claimRewards(msg.sender);
        stakedBalances[msg.sender] -= amount;
        totalStaked -= amount;
        require(super.transfer(msg.sender, amount), "Transfer failed");
        
        if (stakedBalances[msg.sender] == 0) {
            StakingLib.updateStakerArray(stakers, stakerIndex, msg.sender, false);
        }
        
        _recordTransaction(msg.sender, amount, 4, startGas - gasleft());
        emit Unstaked(msg.sender, amount);
    }

    function distributeRewards() external onlyDAO nonReentrant {
        uint256 timeElapsed = block.timestamp - lastRewardUpdate;
        if (timeElapsed == 0 || totalStaked == 0) return;
        
        uint256 totalRewards = (totalStaked * rewardRate * timeElapsed) / 1e18;
        require(rewardPool >= totalRewards, "Insufficient reward pool");
        
        for (uint256 i = 0; i < stakers.length; i++) {
            address user = stakers[i];
            uint256 userReward = StakingLib.calculateReward(stakedBalances[user], totalStaked, totalRewards);
            pendingRewards[user] += userReward;
        }
        
        rewardPool -= totalRewards;
        lastRewardUpdate = block.timestamp;
        emit RewardsDistributed(totalRewards);
    }

    function claimRewards() external nonReentrant {
        _claimRewards(msg.sender);
    }

    function _claimRewards(address user) internal {
        uint256 rewards = pendingRewards[user];
        require(rewards > 0, "No rewards");
        pendingRewards[user] = 0;
        require(super.transfer(user, rewards), "Reward transfer failed");
        emit RewardsClaimed(user, rewards);
    }

    function setDaoContract(address _dao) external onlyOwner {
        daoContract = _dao;
    }

    function setStakingParams(uint256 _period, uint256 _rate) external onlyOwner {
        stakingLockPeriod = _period;
        rewardRate = _rate;
    }

    function fundRewardPool(uint256 amount) external onlyOwner {
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        require(super.transfer(address(this), amount), "Transfer failed");
        rewardPool += amount;
    }

    function getDSMPerformance() external view returns (uint32 gasSaved, uint8 activeSegmentId, uint16 transactionCount) {
        TokenDSM.TradingSegment storage segment = tradingSegments[currentSegmentId];
        return (totalGasSaved, currentSegmentId, segment.transactionCount);
    }

    function excludeFromFees(address account, bool excluded) public onlyOwner {
        _isExcludedFromFees[account] = excluded;
    }

    function isExcludedFromFees(address account) external view returns (bool) {
        return _isExcludedFromFees[account];
    }

    receive() external payable {}
}