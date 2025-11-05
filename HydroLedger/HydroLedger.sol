// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

// DSM Framework for Water Rights Token Optimization
library DSMOptimizer {
    // Temporal segmentation thresholds for water rights data
    uint32 constant public CURRENT_TRADING_WINDOW = 30 days;
    uint32 constant public ARCHIVE_THRESHOLD = 90 days;
    uint32 constant public BATCH_SIZE = 25;
    
    struct WaterTradingData {
        address user;
        uint32 waterVolume;
        uint16 tokenId;
        uint8 status;
        uint32 timestamp;
        bytes32 dataHash;
    }
    
    struct TradingSegment {
        uint32 startTime;
        uint32 endTime;
        uint16 tradeCount;
        uint32 totalVolume;
        bool active;
    }
    
    struct TradeParams {
        uint32 waterVolume;
        uint16 tokenId;
        uint256 amountOutMin;
        uint256 deadline;
        uint8 tradingTier;
        uint32 tradingFrequency;
    }
    
    function classifyTradingTier(uint32 volume, uint32 frequency) internal pure returns (uint8) {
        if (volume > 10000 && frequency > 24) return 1;
        if (volume < 1000 && frequency < 5) return 2;
        return 0;
    }
    
    function shouldExecuteImmediate(uint256 gasPrice, uint32 volume) internal pure returns (bool) {
        return !(gasPrice > 50 gwei && volume < 5000);
    }
}

interface IDexRouter {
    function swapExactTokensForTokens(
        uint amountIn,
        uint amountOutMin,
        address[] calldata path,
        address to,
        uint deadline
    ) external returns (uint[] memory amounts);

    function swapExactTokensForTokensSupportingFeeOnTransferTokens(
        uint amountIn,
        uint amountOutMin,
        address[] calldata path,
        address to,
        uint deadline
    ) external;
}

contract WaterRightsTradingDSM {
    IDexRouter public dexRouter;
    address public waterToken;
    
    mapping(address => mapping(uint32 => DSMOptimizer.WaterTradingData)) public waterTradingEvents;
    mapping(address => uint32[]) public userTradingHistory;
    mapping(uint8 => DSMOptimizer.TradingSegment) public tradingSegments;
    mapping(address => uint32) public userTradingFrequencies;
    
    uint8 public currentSegmentId;
    uint32 public lastSegmentUpdate;
    uint32 public totalGasSaved;
    
    event WaterTradeExecuted(
        address indexed user,
        uint32 waterVolume,
        uint16 tokenId,
        uint32 timestamp,
        uint256 gasUsed,
        uint256 gasSaved
    );
    
    event TradingSegmentUpdated(uint8 segmentId, uint32 startTime, uint32 endTime);
    event DSMGasOptimized(address user, uint256 gasSaved);
    event TradeDeferred(address user, uint32 volume, uint256 gasPrice);
    
    constructor(address _router, address _waterToken) {
        dexRouter = IDexRouter(_router);
        waterToken = _waterToken;
        currentSegmentId = 1;
        lastSegmentUpdate = uint32(block.timestamp);
        
        tradingSegments[1] = DSMOptimizer.TradingSegment({
            startTime: uint32(block.timestamp),
            endTime: uint32(block.timestamp) + DSMOptimizer.CURRENT_TRADING_WINDOW,
            tradeCount: 0,
            totalVolume: 0,
            active: true
        });
    }
    
    // Optimized main function with reduced local variables
    function tradeWaterRightsWithDSM(
        uint32 waterVolume,
        uint16 tokenId,
        uint256 amountOutMin,
        address[] calldata path,
        uint256 deadline
    ) external returns (uint256 gasUsed, uint256 gasSaved) {
        uint256 startGas = gasleft();
        
        // Pack parameters into struct to reduce stack depth
        DSMOptimizer.TradeParams memory params = DSMOptimizer.TradeParams({
            waterVolume: waterVolume,
            tokenId: tokenId,
            amountOutMin: amountOutMin,
            deadline: deadline,
            tradingTier: 0,
            tradingFrequency: 0
        });
        
        uint32 currentTime = uint32(block.timestamp);
        updateTradingSegment(currentTime);
        
        params.tradingFrequency = updateTradingFrequency(msg.sender, currentTime);
        params.tradingTier = DSMOptimizer.classifyTradingTier(params.waterVolume, params.tradingFrequency);
        
        bool shouldExecute = DSMOptimizer.shouldExecuteImmediate(tx.gasprice, params.waterVolume);
        
        if (!shouldExecute) {
            emit TradeDeferred(msg.sender, params.waterVolume, tx.gasprice);
            revert("Trade deferred: high gas prices");
        }
        
        uint256 preTradeGas = gasleft();
        executeTrade(params, path);
        uint256 executionGas = preTradeGas - gasleft();
        
        recordTradingEvent(
            msg.sender,
            params.waterVolume,
            params.tokenId,
            currentTime,
            params.tradingTier,
            executionGas
        );
        
        gasUsed = startGas - gasleft();
        gasSaved = calculateGasSavings(params.waterVolume, params.tradingFrequency, gasUsed);
        totalGasSaved += uint32(gasSaved);
        
        emit DSMGasOptimized(msg.sender, gasSaved);
        emit WaterTradeExecuted(msg.sender, params.waterVolume, params.tokenId, currentTime, gasUsed, gasSaved);
        
        return (gasUsed, gasSaved);
    }
    
    function executeTrade(DSMOptimizer.TradeParams memory params, address[] calldata path) internal {
        uint256 tokenAmount = uint256(params.waterVolume) * 1e18;
        
        if (params.tradingTier == 1) {
            dexRouter.swapExactTokensForTokens(
                tokenAmount,
                params.amountOutMin,
                path,
                msg.sender,
                params.deadline
            );
        } else {
            dexRouter.swapExactTokensForTokensSupportingFeeOnTransferTokens(
                tokenAmount,
                params.amountOutMin,
                path,
                msg.sender,
                params.deadline
            );
        }
    }
    
    function updateTradingSegment(uint32 currentTime) internal {
        DSMOptimizer.TradingSegment storage currentSegment = tradingSegments[currentSegmentId];
        
        if (currentTime > currentSegment.endTime) {
            currentSegment.active = false;
            currentSegmentId++;
            uint32 newStartTime = currentSegment.endTime + 1;
            
            tradingSegments[currentSegmentId] = DSMOptimizer.TradingSegment({
                startTime: newStartTime,
                endTime: newStartTime + DSMOptimizer.CURRENT_TRADING_WINDOW,
                tradeCount: 0,
                totalVolume: 0,
                active: true
            });
            
            lastSegmentUpdate = currentTime;
            emit TradingSegmentUpdated(currentSegmentId, newStartTime, newStartTime + DSMOptimizer.CURRENT_TRADING_WINDOW);
        }
    }
    
    function updateTradingFrequency(address user, uint32 currentTime) internal returns (uint32) {
        uint32[] storage history = userTradingHistory[user];
        uint32 recentTrades = 0;
        
        for (uint256 i = 0; i < history.length; i++) {
            if (history[i] > currentTime - 1 days) {
                recentTrades++;
            }
            if (history[i] < currentTime - 7 days) {
                // Mark for removal (simplified)
                if (i < history.length - 1) {
                    history[i] = history[history.length - 1];
                }
                history.pop();
                if (i >= history.length) break;
            }
        }
        
        userTradingFrequencies[user] = recentTrades;
        return recentTrades;
    }
    
    function recordTradingEvent(
        address user,
        uint32 waterVolume,
        uint16 tokenId,
        uint32 timestamp,
        uint8 tradingTier,
        uint256 executionGas
    ) internal {
        if (timestamp > block.timestamp - DSMOptimizer.ARCHIVE_THRESHOLD) {
            waterTradingEvents[user][timestamp] = DSMOptimizer.WaterTradingData({
                user: user,
                waterVolume: waterVolume,
                tokenId: tokenId,
                status: tradingTier,
                timestamp: timestamp,
                dataHash: keccak256(abi.encode(waterVolume, tokenId, executionGas))
            });
            
            userTradingHistory[user].push(timestamp);
        }
        
        tradingSegments[currentSegmentId].tradeCount++;
        tradingSegments[currentSegmentId].totalVolume += waterVolume;
    }
    
    function calculateGasSavings(uint32 volume, uint32 frequency, uint256 actualGas) internal pure returns (uint256) {
        uint256 baselineGas = 70000 + (uint256(volume) * 15) + (uint256(frequency) * 2000);
        return baselineGas > actualGas ? baselineGas - actualGas : 0;
    }
    
    // View functions
    function getTradingFrequency(address user) public view returns (uint32) {
        return userTradingFrequencies[user];
    }
    
    function getCurrentTradingSegment() public view returns (
        uint8 segmentId,
        uint32 startTime,
        uint32 endTime,
        uint16 tradeCount,
        uint32 totalVolume,
        bool active
    ) {
        DSMOptimizer.TradingSegment storage segment = tradingSegments[currentSegmentId];
        return (
            currentSegmentId,
            segment.startTime,
            segment.endTime,
            segment.tradeCount,
            segment.totalVolume,
            segment.active
        );
    }
    
    function getDSMPerformance() public view returns (
        uint32 savedGas,
        uint8 activeSegment,
        uint32 totalTrades,
        uint32 totalVolume
    ) {
        uint32 trades = 0;
        uint32 volume = 0;
        
        for (uint8 i = 1; i <= currentSegmentId; i++) {
            trades += tradingSegments[i].tradeCount;
            volume += tradingSegments[i].totalVolume;
        }
        
        return (totalGasSaved, currentSegmentId, trades, volume);
    }
    
    // Batch operations
    function batchRecordTrades(DSMOptimizer.WaterTradingData[] memory trades) external {
        require(trades.length <= DSMOptimizer.BATCH_SIZE, "Batch size exceeded");
        
        for (uint256 i = 0; i < trades.length; i++) {
            recordTradingEvent(
                trades[i].user,
                trades[i].waterVolume,
                trades[i].tokenId,
                trades[i].timestamp,
                trades[i].status,
                0
            );
        }
    }
}