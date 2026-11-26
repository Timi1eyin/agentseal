// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

// This is a minimal interface to check if a user holds an Agent ID NFT.
// We use a standard ERC721 balance check.
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256 balance);
}

contract AgentSeal {
    // STATE VARIABLES

    address public agentIdContract = 0x8004A818BFB912233c491871b3d84c89A494BD9e;

    uint256 public constant REVIEW_PERIOD = 7 days;
    uint256 public taskCount = 0;
    enum Status { Open, Claimed, Submitted, Completed, Rejected }

    struct Task {
        uint256 id;
        address payable poster;
        address payable worker;
        uint 256 reward;
        string description;
        string proof;
        Status status;
        uint256 submittedAt;
    }
    // Store all tasks in a mapping
    mapping(uint256 => Task) public tasks;
    
    // Store the on-chain reputation of each worker address
    mapping(address => uint256) public reputationScore;

    // MODIFIERS
    
    // This ensures only people with an Agent ID can use the app

    modifier onlyAgent() {
        // If the placeholder is still zero, we skip the check so you can test the app!

        if (agentIdContract != address(0)) {
            require(
                IAgentID(agentIdContract).balanceOf(msg.sender) > 0, 
                "Access Denied: You must hold a Binance Agent ID."
            );
        }
        _;
    }

    // 3. CORE FUNCTIONS 

    // Step 1: Poster creates a task and locks the money in escrow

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
            submittedAt: 0
        });
    }

    // Step 2: A worker claims the task

    function claimTask(uint256 _taskId) external onlyAgent {
        Task storage task = tasks[_taskId];
        require(task.status == Status.Open, "Task is not open");
        require(task.poster != msg.sender, "You cannot claim your own task");

        task.worker = payable(msg.sender);
        task.status = Status.Claimed;
    }

    // Step 3: Worker submits proof and starts the 7-day timer

    function submitWork(uint256 _taskId, string memory _proof) external {
        Task storage task = tasks[_taskId];
        require(task.worker == msg.sender, "Only the assigned worker can submit");
        require(task.status == Status.Claimed, "Task must be claimed first");

        task.proof = _proof;
        task.submittedAt = block.timestamp; // Starts the timer
        task.status = Status.Submitted;
    }

    // Step 4a: Poster approves work (Releases funds & updates reputation)

    function approveWork(uint256 _taskId) external {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only the poster can approve");
        require(task.status == Status.Submitted, "Work must be submitted first");

        task.status = Status.Completed;
        
        // Update Reputation tied to the worker's Agent ID/Wallet
        reputationScore[task.worker] += 1;

        // Release funds to the worker
        task.worker.transfer(task.reward);
    }

    // Step 4b: Poster rejects work (Fixes the Loophole)

    function rejectWork(uint256 _taskId) external {
        Task storage task = tasks[_taskId];
        require(task.poster == msg.sender, "Only the poster can reject");
        require(task.status == Status.Submitted, "Work must be submitted first");

        // Reset task to Open so someone else can do it
        
        task.worker = payable(address(0));
        task.proof = "";
        task.submittedAt = 0;
        task.status = Status.Open;
    }

    // Step 5: Auto-Release (Fixes the deadlock)

    function claimAutoRelease(uint256 _taskId) external {
        Task storage task = tasks[_taskId];
        require(task.worker == msg.sender, "Only the worker can claim");
        require(task.status == Status.Submitted, "Work is not submitted");
        require(block.timestamp >= task.submittedAt + REVIEW_PERIOD, "Review period is still active");

        task.status = Status.Completed;
        
        // Update Reputation
        reputationScore[task.worker] += 1;

        // Release funds to the worker because the poster went inactive
        task.worker.transfer(task.reward);
    }

}