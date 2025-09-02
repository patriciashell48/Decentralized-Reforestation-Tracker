# 🌳 Decentralized Reforestation Tracker

A blockchain-based smart contract system that incentivizes and tracks tree planting efforts through verified rewards. Plant trees, get verified, earn rewards! 🌱

## 🚀 Features

- 📋 **Project Creation**: Create reforestation projects with specific targets
- 💰 **Funding System**: Fund projects to create reward pools
- 🌲 **Planting Records**: Record tree planting activities with location details
- ✅ **Verification System**: Authorized verifiers validate planting claims
- 🎁 **Reward Distribution**: Automatic STX rewards for verified plantings
- 📊 **User Statistics**: Track individual contributions and achievements

## 🛠 Contract Functions

### Project Management
- `create-project` - Create a new reforestation project
- `fund-project` - Add STX to project reward pool
- `add-verifier` - Authorize verifiers for a project
- `deactivate-project` - Deactivate a project

### Planting & Verification
- `record-planting` - Record tree planting activity
- `verify-planting` - Verify planted trees (verifiers only)
- `claim-reward` - Claim STX rewards for verified plantings

### Read-Only Functions
- `get-project` - Get project details
- `get-planting` - Get planting record details
- `get-user-stats` - Get user statistics
- `is-project-verifier` - Check if user is project verifier
- `get-reward-per-tree` - Get current reward rate

## 💡 How It Works

1. **🏗 Create Project**: Users create reforestation projects with target tree counts
2. **💵 Fund Projects**: Anyone can fund projects to build reward pools
3. **🌱 Plant Trees**: Users record their tree planting activities
4. **🔍 Verification**: Authorized verifiers validate planting claims
5. **💰 Earn Rewards**: Verified planters claim STX rewards automatically

## 🎯 Usage Example

```clarity
;; Create a project
(contract-call? .reforestation-tracker create-project "Amazon Restoration" "Brazil" u1000)

;; Fund the project
(contract-call? .reforestation-tracker fund-project u1 u10000000)

;; Record tree planting
(contract-call? .reforestation-tracker record-planting u1 u50 "GPS: -3.4653, -62.2159")

;; Verify planting (as verifier)
(contract-call? .reforestation-tracker verify-planting u1)

;; Claim rewards
(contract-call? .reforestation-tracker claim-reward u1)
```

## 🔧 Configuration

- Default reward per tree: 1 STX (1,000,000 microSTX)
- Project creators automatically become verifiers
- Only contract owner can modify reward rates

## 📈 Statistics Tracking

The contract tracks comprehensive statistics for each user:
- 🌳 Trees planted
- ✅ Trees verified (for verifiers)
- 💰 Total rewards earned
- 📋 Projects created

## 🌍 Environmental Impact

Every verified tree contributes to:
- 🌬 Carbon dioxide reduction
- 🏠 Wildlife habitat restoration
- 💧 Soil and water conservation
- 🌡 Climate change mitigation

Start your reforestation journey today! 🌿
```

**Git Commit Message:**
```
feat: implement decentralized reforestation tracker MVP with STX rewards
```

**GitHub Pull Request Title:**
```
🌳 Add Decentralized Reforestation Tracker Smart Contract
```

**GitHub Pull Request Description:**
```
## 🌱 What's Added

This PR introduces a complete decentralized reforestation tracking system built on Stacks blockchain.

### ✨ Key Features
- **Project Management**: Create and fund reforestation projects
- **Verification System**: Authorized verifiers validate tree planting claims  
- **Reward Distribution**: Automatic STX rewards for verified plantings
- **Statistics Tracking**: Comprehensive user activity monitoring
- **Access Control**: Role-based permissions for project creators and verifiers

### 🏗 Technical Implementation
- Complete Clarity smart contract (150+ lines)
- Comprehensive error handling and validation
- Efficient data structures using maps and variables
- Read-only functions for easy data access
- STX transfer integration for reward payments

### 📋 Contract Functions
- Project creation and funding
- Tree planting recording and verification
- Reward claiming mechanism
- User statistics and project management

Ready for deployment and testing! 🚀
