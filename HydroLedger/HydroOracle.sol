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

// DSM Library for Oracle Optimization
library OracleDSM {
    // Temporal segmentation constants
    uint32 constant public HIGH_FREQUENCY_WINDOW = 1 hours;
    uint32 constant public MEDIUM_FREQUENCY_WINDOW = 6 hours;
    uint32 constant public LOW_FREQUENCY_WINDOW = 24 hours;
    uint16 constant public BATCH_SIZE = 50;
    
    // Optimized oracle data structure
    struct OptimizedRound {
        uint32 timestamp;        // 4 bytes
        int88 price;            // 11 bytes (sufficient for price values)
        uint8 frequency;        // 1 byte frequency classification
        uint16 volatility;      // 2 bytes volatility score
    }
    
    // DSM Segment for temporal organization
    struct TemporalSegment {
        uint32 startTime;
        uint32 endTime;
        uint16 updatesCount;
        uint16 highFrequencyUpdates;
        uint8 segmentType;
        bool active;
    }
    
    // DSM Classification algorithm for update frequency
    function classifyUpdateFrequency(uint32 currentTime, uint32 lastUpdate, uint16 volatility) internal pure returns (uint8) {
        uint32 timeSinceUpdate = currentTime - lastUpdate;
        
        if (volatility > 500) {
            return 1; // High volatility - high frequency updates needed
        } else if (timeSinceUpdate < HIGH_FREQUENCY_WINDOW) {
            return 2; // Recent update - medium frequency
        } else if (timeSinceUpdate > LOW_FREQUENCY_WINDOW) {
            return 3; // Stale data - high priority update
        }
        return 0; // Standard frequency
    }
    
    // Gas-aware update decision
    function shouldUpdateImmediate(uint256 gasPrice, uint8 frequencyType, uint16 volatility) internal pure returns (bool) {
        if (gasPrice > 50 gwei && frequencyType == 0) {
            return false; // Defer standard updates during high gas
        }
        if (volatility > 300 && frequencyType == 1) {
            return true; // Always update during high volatility
        }
        return true;
    }
    
    // Calculate volatility between prices
    function calculateVolatility(int256 previousPrice, int256 currentPrice) internal pure returns (uint16) {
        if (previousPrice == 0) return 0;
        
        uint256 absChange = uint256(abs(currentPrice - previousPrice));
        uint256 volatility = (absChange * 10000) / uint256(abs(previousPrice));
        
        return uint16(volatility > type(uint16).max ? type(uint16).max : volatility);
    }
    
    // Absolute value for int256
    function abs(int256 x) internal pure returns (int256) {
        return x >= 0 ? x : -x;
    }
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

contract HydroOracle {
    using OracleDSM for OracleDSM.OptimizedRound;
    
    struct RoundData {
        int256 answer;
        uint256 startedAt;
        uint256 updatedAt;
        uint80 answeredInRound;
    }
    
    mapping(uint80 => RoundData) private _rounds;
    mapping(uint8 => OracleDSM.TemporalSegment) public temporalSegments;
    
    // DSM Optimized Storage
    mapping(uint80 => OracleDSM.OptimizedRound) public optimizedRounds;
    
    uint80 private _latestRoundId;
    uint8 private constant MAX_ROUNDS = 100;
    uint8 public currentSegmentId;
    uint32 public lastSegmentUpdate;
    uint32 public totalGasSaved;

    // Decimals for the price (e.g., 8 for consistency with price feeds)
    uint8 private constant _decimals = 8;

    // Description of the feed
    string private constant _description = "Custom Water Level Oracle with DSM";

    // Version of the aggregator
    uint256 private constant _version = 2;

    // Events
    event AnswerUpdated(int256 indexed current, uint256 indexed roundId, uint256 updatedAt);
    event DSMGasOptimized(address indexed updater, uint256 gasSaved, uint8 operationType);
    event TemporalSegmentUpdated(uint8 segmentId, uint32 startTime, uint32 endTime);
    event BatchOperationExecuted(uint16 batchSize, uint256 gasSaved);

    address public owner;

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }

    constructor(address initialOwner, int256 initialPrice) {
        require(initialOwner != address(0), "Invalid owner address");
        require(initialPrice > 0, "Initial price must be positive");
        
        owner = initialOwner;
        _latestRoundId = 1;
        
        // Initialize first round
        _rounds[_latestRoundId] = RoundData({
            answer: initialPrice,
            startedAt: block.timestamp,
            updatedAt: block.timestamp,
            answeredInRound: _latestRoundId
        });
        
        // Initialize DSM optimized round
        optimizedRounds[_latestRoundId] = OracleDSM.OptimizedRound({
            timestamp: uint32(block.timestamp),
            price: int88(initialPrice),
            frequency: 0,
            volatility: 0
        });
        
        // Initialize DSM temporal segment
        currentSegmentId = 1;
        lastSegmentUpdate = uint32(block.timestamp);
        temporalSegments[1] = OracleDSM.TemporalSegment({
            startTime: uint32(block.timestamp),
            endTime: uint32(block.timestamp) + OracleDSM.HIGH_FREQUENCY_WINDOW,
            updatesCount: 1,
            highFrequencyUpdates: 0,
            segmentType: 1,
            active: true
        });
        
        emit AnswerUpdated(initialPrice, _latestRoundId, block.timestamp);
    }

    /**
     * @notice Update the water level (price) with DSM optimization. Only callable by owner.
     * @param newPrice The new water level value (e.g., in some unit like meters * 10^8).
     */
    function updatePrice(int256 newPrice) external onlyOwner {
        uint256 startGas = gasleft();
        
        require(newPrice > 0, "Price must be positive");
        
        // DSM: Update temporal segment
        updateTemporalSegment(uint32(block.timestamp));
        
        // DSM: Calculate volatility and frequency
        int256 previousPrice = _rounds[_latestRoundId].answer;
        uint16 volatility = OracleDSM.calculateVolatility(previousPrice, newPrice);
        uint8 frequencyType = OracleDSM.classifyUpdateFrequency(
            uint32(block.timestamp), 
            uint32(_rounds[_latestRoundId].updatedAt), 
            volatility
        );
        
        // DSM: Gas-aware execution decision
        require(OracleDSM.shouldUpdateImmediate(tx.gasprice, frequencyType, volatility), 
            "Deferred due to high gas prices or low priority");
        
        _latestRoundId++;
        
        // Remove oldest round if exceeding max (DSM optimized cleanup)
        if (_latestRoundId > MAX_ROUNDS) {
            uint80 oldestRound = _latestRoundId - MAX_ROUNDS;
            delete _rounds[oldestRound];
            delete optimizedRounds[oldestRound];
        }
        
        // Store full round data
        _rounds[_latestRoundId] = RoundData({
            answer: newPrice,
            startedAt: block.timestamp,
            updatedAt: block.timestamp,
            answeredInRound: _latestRoundId
        });
        
        // DSM: Store optimized round data
        optimizedRounds[_latestRoundId] = OracleDSM.OptimizedRound({
            timestamp: uint32(block.timestamp),
            price: int88(newPrice),
            frequency: frequencyType,
            volatility: volatility
        });
        
        // Update temporal segment statistics
        temporalSegments[currentSegmentId].updatesCount++;
        if (frequencyType == 1) {
            temporalSegments[currentSegmentId].highFrequencyUpdates++;
        }
        
        // DSM: Track gas savings
        uint256 gasUsed = startGas - gasleft();
        uint256 baselineGas = 60000;
        if (baselineGas > gasUsed) {
            totalGasSaved += uint32(baselineGas - gasUsed);
            emit DSMGasOptimized(msg.sender, baselineGas - gasUsed, 1);
        }
        
        emit AnswerUpdated(newPrice, _latestRoundId, block.timestamp);
    }

    /**
     * @notice DSM Algorithm: Temporal Segment Management
     */
    function updateTemporalSegment(uint32 currentTime) internal {
        OracleDSM.TemporalSegment storage currentSegment = temporalSegments[currentSegmentId];
        
        if (currentTime > currentSegment.endTime) {
            currentSegment.active = false;
            currentSegmentId++;
            
            // Determine new segment type based on previous activity
            uint8 newSegmentType = currentSegment.highFrequencyUpdates > 10 ? 1 : 0;
            
            temporalSegments[currentSegmentId] = OracleDSM.TemporalSegment({
                startTime: currentSegment.endTime + 1,
                endTime: currentSegment.endTime + 1 + (newSegmentType == 1 ? 
                    OracleDSM.HIGH_FREQUENCY_WINDOW : OracleDSM.MEDIUM_FREQUENCY_WINDOW),
                updatesCount: 0,
                highFrequencyUpdates: 0,
                segmentType: newSegmentType,
                active: true
            });
            
            lastSegmentUpdate = currentTime;
            emit TemporalSegmentUpdated(currentSegmentId, 
                temporalSegments[currentSegmentId].startTime, 
                temporalSegments[currentSegmentId].endTime);
        }
    }

    /**
     * @notice Batch update prices for gas efficiency (DSM optimized)
     */
    function batchUpdatePrices(int256[] calldata newPrices) external onlyOwner {
        require(newPrices.length <= OracleDSM.BATCH_SIZE, "Batch size exceeded");
        
        uint256 startGas = gasleft();
        
        for (uint256 i = 0; i < newPrices.length; i++) {
            require(newPrices[i] > 0, "Price must be positive");
            _latestRoundId++;
            
            if (_latestRoundId > MAX_ROUNDS) {
                uint80 oldestRound = _latestRoundId - MAX_ROUNDS;
                delete _rounds[oldestRound];
                delete optimizedRounds[oldestRound];
            }
            
            _rounds[_latestRoundId] = RoundData({
                answer: newPrices[i],
                startedAt: block.timestamp,
                updatedAt: block.timestamp,
                answeredInRound: _latestRoundId
            });
            
            optimizedRounds[_latestRoundId] = OracleDSM.OptimizedRound({
                timestamp: uint32(block.timestamp),
                price: int88(newPrices[i]),
                frequency: 0,
                volatility: 0
            });
            
            emit AnswerUpdated(newPrices[i], _latestRoundId, block.timestamp);
        }
        
        // Update temporal segment
        updateTemporalSegment(uint32(block.timestamp));
        temporalSegments[currentSegmentId].updatesCount += uint16(newPrices.length);
        
        // DSM: Track batch gas savings
        uint256 gasUsed = startGas - gasleft();
        uint256 individualGas = newPrices.length * 55000;
        if (individualGas > gasUsed) {
            emit BatchOperationExecuted(uint16(newPrices.length), individualGas - gasUsed);
        }
    }

    /**
     * @notice Get optimized round data using DSM storage
     */
    function getOptimizedRoundData(uint80 _roundId) external view returns (
        uint80 roundId,
        int88 price,
        uint32 timestamp,
        uint8 frequency,
        uint16 volatility
    ) {
        require(_roundId > 0 && _roundId <= _latestRoundId && _roundId > _latestRoundId - MAX_ROUNDS, "Round not found");
        OracleDSM.OptimizedRound memory round = optimizedRounds[_roundId];
        return (_roundId, round.price, round.timestamp, round.frequency, round.volatility);
    }

    /**
     * @notice DSM Performance Analytics
     */
    function getDSMPerformance() external view returns (
        uint32 gasSaved,
        uint8 activeSegmentId,
        uint16 updatesCount,
        uint16 highFrequencyUpdates,
        uint8 segmentType
    ) {
        OracleDSM.TemporalSegment storage segment = temporalSegments[currentSegmentId];
        return (totalGasSaved, currentSegmentId, segment.updatesCount, segment.highFrequencyUpdates, segment.segmentType);
    }

    /**
     * @notice Get current volatility level
     */
    function getCurrentVolatility() external view returns (uint16) {
        if (_latestRoundId < 2) return 0;
        
        OracleDSM.OptimizedRound memory current = optimizedRounds[_latestRoundId];
        OracleDSM.OptimizedRound memory previous = optimizedRounds[_latestRoundId - 1];
        
        return OracleDSM.calculateVolatility(previous.price, current.price);
    }

    /**
     * @notice Check if update is recommended based on DSM analysis
     */
    function isUpdateRecommended() external view returns (bool recommended, uint8 reason) {
        if (_latestRoundId == 0) return (true, 1); // No data yet
        
        OracleDSM.OptimizedRound memory latest = optimizedRounds[_latestRoundId];
        uint32 timeSinceUpdate = uint32(block.timestamp) - latest.timestamp;
        
        if (timeSinceUpdate > OracleDSM.LOW_FREQUENCY_WINDOW) {
            return (true, 2); // Stale data
        }
        if (latest.volatility > 500) {
            return (true, 3); // High volatility
        }
        if (timeSinceUpdate > OracleDSM.HIGH_FREQUENCY_WINDOW && latest.frequency == 1) {
            return (true, 4); // High frequency segment needs update
        }
        
        return (false, 0);
    }

    // Implement the interface functions

    function decimals() external pure returns (uint8) {
        return _decimals;
    }

    function description() external pure returns (string memory) {
        return _description;
    }

    function version() external pure returns (uint256) {
        return _version;
    }

    function getRoundData(uint80 _roundId)
        external
        view
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        )
    {
        require(_roundId > 0 && _roundId <= _latestRoundId && _roundId > _latestRoundId - MAX_ROUNDS, "Round not found");
        RoundData memory round = _rounds[_roundId];
        return (_roundId, round.answer, round.startedAt, round.updatedAt, round.answeredInRound);
    }

    function latestRoundData()
        external
        view
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        )
    {
        RoundData memory round = _rounds[_latestRoundId];
        return (_latestRoundId, round.answer, round.startedAt, round.updatedAt, round.answeredInRound);
    }

    /**
     * @notice Transfer ownership
     */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Invalid new owner address");
        owner = newOwner;
    }
}