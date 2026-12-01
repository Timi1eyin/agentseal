**AgentSeal**
Sybil-resistant micro-task board on BNB Chain powered by Binance Agent IDs, excrow  smart contracts, and on-chain reputation.

** LIVE LINKS**
** Live Demo: ** https://github.com/Timi1eyin/agentseal
** Smart contract (BSC Testnet): ** https://testnet.bscscan.com/address/0x17392cCcc64F952e50fDD69311c9d7cd7cf876D6

**1. THE PROBLEM**
Decentralized micro-task platforms currently suffer from three major issues:
• Trust & Escrow: Workers don't know if they will get paid, and posters don't know if the work will be done.
• Sybil Attacks: Anyone can create unlimited fake accounts to spam tasks or submit fake work.
• Deadlocks: If a poster goes inactive, the worker's funds get locked in the smart contract forever.

**2. THE SOLUTION**
AgentSeal combines escrow smart contracts with Binance Agent IDs. These non-transferable IDs provide sybil-resistant identity and permanent on-chain reputation, creating a secure trust layer for BNB Chain micro-tasks.

**3. HOW IT WORKS (CORE FLOW)**
• Post: A poster (holding an Agent ID) creates a task and locks the reward in the smart contract.
• Claim: A worker (holding an Agent ID) claims the task.
• Submit: The worker completes the task and submits proof (e.g., a URL) on-chain. A review timer begins.
• Approve/Reject: The poster reviews the proof. If approved, the escrow releases funds to the worker. If rejected, the task returns to the open market.
• Auto-Release: To prevent deadlocks, if the poster is inactive and does not approve/reject within the 7-day window, the worker can automatically withdraw the funds.
• Reputation: Successful completion permanently increases the worker's on-chain reputation score tied directly to their Agent ID.

**4. AGENT ID INTEGRATION (HACKATHON CRITERIA)**
• Access Control: Only verified Agent ID holders can create or claim tasks.
• Reputation: The worker's track record is permanently bound to their Agent ID, preventing identity fraud.
• Payments: Payouts are sent directly to the wallet associated with the verified Agent ID.

**5. TECH STACK**
• Smart Contracts: Solidity (Deployed on BNB Chain)
• Frontend: React.js (or Next.js), Ethers.js for wallet connection.
• Identity: Binance Agent ID Contract Integration.

**6. MVP SCOPE (WHAT IS BUILT)**
• Smart contract for task creation, escrow locking, and reputation tracking.
• Web interface for posting tasks, claiming tasks, and submitting proof.
• Time-based auto-release and manual reject functions to prevent locked funds.
