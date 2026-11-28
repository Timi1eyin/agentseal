// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

// NEW: Import ReentrancyGuard from OpenZeppelin for security
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

interface IAgentID {
    function balanceOf(address owner) external view returns (uint256 balance);
}

// NEW: Inherit from ReentrancyGuard
contract AgentSeal is ReentrancyGuard {
    
    address public agentIdContract = 0x8004A818BFB912233c491871b3d84c89A494BD9e;
    uint256 public constant REVIEW_PERIOD = 7 days;
    uint256 public taskCount = 0;

    enum Status { Open, Claimed, Submitted, Completed, Cancelled }

    struct Task {
        uint256 id;
        address payable poster;
        address payable worker;
        uint256 reward;
        string description;
        string proof;
        Status status;
        uint256 claimedAt; // NEW: To track abandoned tasks
        uint256 submittedAt;
    }

    mapping(uint256 => Task) public tasks;
    mapping(address => uint256) public reputationScore;

    // NEW: Events to notify the frontend
    event TaskCreated(uint256 indexed id, address indexed poster, uint256 reward);
    event TaskClaimed(uint256 indexed id, address indexed worker);
    event WorkSubmitted(uint256 indexed id, string proof);
    event WorkApproved(uint256 indexed id, address indexed worker, uint256 reward);
    event WorkRejected(uint256 indexed id);
    event TaskCancelled(uint256 indexed id);

    modifier onlyAgent() {
        // Commented out for testing
        // if (agentIdContract != address(0)) {
        //     require(
        //         IAgentID(agentIdContract).balanceOf(msg.sender) > 0, 
        //         "Access Denied: You must hold a Binance Agent ID."
        //     );
        // }
        _;
    }

    function createTask(string memory _description) external payable onlyAgent {
        require(msg.value > 0, "Reward must be greater than 0");

        taskCount++;
        tasks[taskCount] = Task({
            id: taskCount,
            poster: payable(msg.sender),
            worker: payable(address(0)),
            reward: msg.value,
            description: _description,
            proof: "",
            status: Status.Open,
            claimedAt: 0,
            submittedAt: 0
        });

        emit TaskCreated(taskCount, msg.sender, msg.value); // NEW
    }

    // NEW: Poster can cancel if no one has claimed the task yet
    function cancelTask(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only poster can cancel");
        require(task.status == Status.Open, "Task is already claimed or completed");

        task.status = Status.Cancelled;
        (bool success, ) = task.poster.call{value: task.reward}("");
        require(success, "Refund failed");

        emit TaskCancelled(_taskId);
    }

    function claimTask(uint256 _taskId) external onlyAgent {
        Task storage task = tasks[_taskId];
        require(task.status == Status.Open, "Task is not open");
        require(task.poster != msg.sender, "You cannot claim your own task");

        task.worker = payable(msg.sender);
        task.status = Status.Claimed;
        task.claimedAt = block.timestamp; // NEW: Start abandoned timer

        emit TaskClaimed(_taskId, msg.sender); // NEW
    }

    // NEW: Poster can reclaim funds if the worker disappears for 7 days
    function reclaimAbandonedTask(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only poster can reclaim");
        require(task.status == Status.Claimed, "Task is not in claimed state");
        require(block.timestamp >= task.claimedAt + REVIEW_PERIOD, "Worker still has time");

        task.status = Status.Cancelled;
        task.worker = payable(address(0));

        (bool success, ) = task.poster.call{value: task.reward}("");
        require(success, "Refund failed");

        emit TaskCancelled(_taskId);
    }

    function submitWork(uint256 _taskId, string memory _proof) external {
        Task storage task = tasks[_taskId];
        require(task.worker == msg.sender, "Only the assigned worker can submit");
        require(task.status == Status.Claimed, "Task must be claimed first");

        task.proof = _proof;
        task.submittedAt = block.timestamp; 
        task.status = Status.Submitted;

        emit WorkSubmitted(_taskId, _proof); // NEW
    }

    function approveWork(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only the poster can approve");
        require(task.status == Status.Submitted, "Work must be submitted first");

        task.status = Status.Completed;
        reputationScore[task.worker] += 1;

        (bool success, ) = task.worker.call{value: task.reward}("");
        require(success, "Transfer failed");

        emit WorkApproved(_taskId, task.worker, task.reward); // NEW
    }

    function rejectWork(uint256 _taskId) external {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only the poster can reject");
        require(task.status == Status.Submitted, "Work must be submitted first");

        task.worker = payable(address(0));
        task.proof = "";
        task.submittedAt = 0;
        task.status = Status.Open; // Resets to open for someone else

        emit WorkRejected(_taskId); // NEW
    }

    function claimAutoRelease(uint256 _taskId) external nonReentrant {
        Task storage task = tasks[_taskId];
        require(task.worker == msg.sender, "Only the worker can claim");
        require(task.status == Status.Submitted, "Work is not submitted");
        require(block.timestamp >= task.submittedAt + REVIEW_PERIOD, "Review period is still active");

        task.status = Status.Completed;
        reputationScore[task.worker] += 1;

        (bool success, ) = task.worker.call{value: task.reward}("");
        require(success, "Transfer failed");
    }
}