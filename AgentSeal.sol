// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IAgentID {
    function balanceOf(address owner) external view returns (uint256 balance);
}

contract AgentSeal is ReentrancyGuard {
    
    address public agentIdContract = 0x8004A818BFB912233c491871b3d84c89A494BD9e;
    address public owner;
    
    // SECURITY
    uint256 public reviewPeriod; 
    uint256 public constant MAX_REWARD = 0.1 ether; // Security: Cap the reward to prevent massive losses
    
    uint256 public taskCount = 0;

    // Added 'Disputed' to the state machine
    enum Status { Open, Claimed, Submitted, Completed, Cancelled, Disputed }

    struct Task {
        uint256 id;
        address payable poster;
        address payable worker;
        uint256 reward;
        string description;
        string proof;
        Status status;
        uint256 claimedAt;
        uint256 submittedAt;
    }

    mapping(uint256 => Task) public tasks;
    mapping(address => uint256) public reputationScore;

    event TaskCreated(uint256 indexed id, address indexed poster, uint256 reward);
    event TaskClaimed(uint256 indexed id, address indexed worker);
    event WorkSubmitted(uint256 indexed id, string proof);
    event WorkApproved(uint256 indexed id, address indexed worker, uint256 reward);
    event WorkRejected(uint256 indexed id);
    event TaskCancelled(uint256 indexed id);
    event TaskDisputed(uint256 indexed id);

    constructor(uint256 _reviewPeriodInSeconds) {
        owner = msg.sender;
        reviewPeriod = _reviewPeriodInSeconds;
    }

    modifier onlyAgent() {
        if (agentIdContract != address(0)) {
            require(IAgentID(agentIdContract).balanceOf(msg.sender) > 0, "Access Denied: Must hold Agent ID");
        }
        _;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this");
        _;
    }

    function createTask(string memory _description) external payable onlyAgent {
        require(msg.value > 0, "Reward must be > 0");
        require(msg.value <= MAX_REWARD, "Reward exceeds maximum allowed");

        taskCount++;
        tasks[taskCount] = Task({
            id: taskCount, poster: payable(msg.sender), worker: payable(address(0)),
            reward: msg.value, description: _description, proof: "",
            status: Status.Open, claimedAt: 0, submittedAt: 0
        });

        emit TaskCreated(taskCount, msg.sender, msg.value);
    }

    function cancelTask(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only poster can cancel");
        require(task.status == Status.Open, "Task already claimed");

        task.status = Status.Cancelled;
        (bool success, ) = task.poster.call{value: task.reward}("");
        require(success, "Refund failed");
        emit TaskCancelled(_taskId);
    }

    function claimTask(uint256 _taskId) external onlyAgent {
        Task storage task = tasks[_taskId];
        require(task.status == Status.Open, "Task not open");
        require(task.poster != msg.sender, "Cannot claim own task");

        task.worker = payable(msg.sender);
        task.status = Status.Claimed;
        task.claimedAt = block.timestamp;
        emit TaskClaimed(_taskId, msg.sender);
    }

    function reclaimAbandonedTask(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only poster can reclaim");
        require(task.status == Status.Claimed, "Task not in claimed state");
        require(block.timestamp >= task.claimedAt + reviewPeriod, "Worker still has time");

        task.status = Status.Cancelled;
        task.worker = payable(address(0));
        (bool success, ) = task.poster.call{value: task.reward}("");
        require(success, "Refund failed");
        emit TaskCancelled(_taskId);
    }

    function submitWork(uint256 _taskId, string memory _proof) external {
        Task storage task = tasks[_taskId];
        require(task.worker == msg.sender, "Only worker can submit");
        require(task.status == Status.Claimed, "Task must be claimed");

        task.proof = _proof;
        task.submittedAt = block.timestamp; 
        task.status = Status.Submitted;
        emit WorkSubmitted(_taskId, _proof);
    }

    function approveWork(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only poster can approve");
        require(task.status == Status.Submitted, "Work not submitted");

        task.status = Status.Completed;
        reputationScore[task.worker] += 1;
        (bool success, ) = task.worker.call{value: task.reward}("");
        require(success, "Transfer failed");
        emit WorkApproved(_taskId, task.worker, task.reward);
    }

    function rejectWork(uint256 _taskId) external {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only poster can reject");
        require(task.status == Status.Submitted, "Work not submitted");

        task.worker = payable(address(0));
        task.proof = "";
        task.submittedAt = 0;
        task.status = Status.Open;
        emit WorkRejected(_taskId);
    }

    function claimAutoRelease(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.worker == msg.sender, "Only worker can claim");
        require(task.status == Status.Submitted, "Work not submitted");
        require(block.timestamp >= task.submittedAt + reviewPeriod, "Review period active");

        task.status = Status.Completed;
        reputationScore[task.worker] += 1;
        (bool success, ) = task.worker.call{value: task.reward}("");
        require(success, "Transfer failed");
    }

    //  DISPUTE FUNCTIONS 

    // If poster refuses to approve or reject, the worker can trigger a dispute
    function disputeTask(uint256 _taskId) external {
        Task storage task = tasks[_taskId];
        require(msg.sender == task.worker || msg.sender == task.poster, "Not involved in task");
        require(task.status == Status.Submitted, "Can only dispute submitted work");
        
        task.status = Status.Disputed;
        emit TaskDisputed(_taskId);
    }

    // The Owner resolves the dispute and pays the winner
    function resolveDispute(uint256 _taskId, bool _payWorker) external onlyOwner nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.status == Status.Disputed, "Task is not disputed");

        task.status = Status.Completed; // Resolve it
        
        if (_payWorker) {
            reputationScore[task.worker] += 1;
            (bool success, ) = task.worker.call{value: task.reward}("");
            require(success, "Transfer to worker failed");
        } else {
            (bool success, ) = task.poster.call{value: task.reward}("");
            require(success, "Refund to poster failed");
        }
    }
}