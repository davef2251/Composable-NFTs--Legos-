# 🧩 Composable NFTs (Legos) 

A Clarity smart contract that enables NFTs to be composed together like building blocks! Create nested NFT structures where tokens can contain other tokens, unlocking creative possibilities for digital assets.

## 🌟 Features

- **🎨 Mint Custom NFTs**: Create unique tokens with metadata
- **🔗 Compose NFTs**: Attach child NFTs to parent NFTs
- **🔓 Decompose NFTs**: Detach child NFTs from parent NFTs  
- **🏗️ Nested Structures**: Build complex hierarchical NFT compositions
- **🔒 Smart Locking**: Child NFTs are automatically locked when composed
- **📊 Composition Analytics**: Track depth and total components
- **🛡️ Owner Protection**: Only NFT owners can perform operations
- **🔑 Permission Delegation**: Grant composition rights to other users without transferring ownership
- **⚡ Batch Operations**: Execute multiple operations in single transactions for maximum efficiency
- **💎 Royalty System**: Perpetual creator earnings with comprehensive revenue analytics

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

1. Clone this repository
2. Navigate to the project directory
3. Run `clarinet check` to verify contract syntax

## 📖 Usage Guide

### Basic Operations

#### 🎯 Mint an NFT
```clarity
(contract-call? .composable-nfts mint 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  "My NFT" 
  "A custom composable NFT" 
  "https://example.com/image.png")
```

#### 🔄 Transfer an NFT
```clarity
(contract-call? .composable-nfts transfer 
  u1 
  tx-sender 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### 🔥 Burn an NFT
```clarity
(contract-call? .composable-nfts burn u1)
```

### Composition Operations

#### 🧩 Compose NFTs (Attach Child to Parent)
```clarity
(contract-call? .composable-nfts compose u1 u2)
```
This attaches NFT #2 as a child of NFT #1. The child NFT becomes locked and cannot be transferred independently.

#### 🔓 Decompose NFTs (Detach Specific Child)
```clarity
(contract-call? .composable-nfts decompose u1 u2)
```
This detaches NFT #2 from its parent NFT #1. The child NFT becomes unlocked and can be transferred again.

#### 🔓 Decompose All Children
```clarity
(contract-call? .composable-nfts decompose-all u1)
```
This detaches all children from NFT #1 in a single operation.

### Permission Delegation

#### 🔑 Grant Token-Specific Permission
```clarity
(contract-call? .composable-nfts approve-token-operator u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```
Allows the specified principal to compose/decompose NFT #1.

#### 🌐 Grant Global Permission
```clarity
(contract-call? .composable-nfts approve-global-operator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```
Allows the specified principal to compose/decompose all NFTs you own.

#### ❌ Revoke Token Permission
```clarity
(contract-call? .composable-nfts revoke-token-operator u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### ❌ Revoke Global Permission
```clarity
(contract-call? .composable-nfts revoke-global-operator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Batch Operations

#### ⚡ Batch Mint Multiple NFTs
```clarity
(contract-call? .composable-nfts batch-mint 
  (list 
    { recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, name: "NFT 1", description: "First NFT", image: "image1.png" }
    { recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, name: "NFT 2", description: "Second NFT", image: "image2.png" }
  ))
```
Mints multiple NFTs in a single transaction, returning list of token IDs.

#### ⚡ Batch Compose Multiple Pairs
```clarity
(contract-call? .composable-nfts batch-compose 
  (list 
    { parent-id: u1, child-id: u2 }
    { parent-id: u1, child-id: u3 }
    { parent-id: u4, child-id: u5 }
  ))
```
Composes multiple parent-child relationships in one transaction.

#### ⚡ Batch Decompose Multiple Pairs
```clarity
(contract-call? .composable-nfts batch-decompose 
  (list 
    { parent-id: u1, child-id: u2 }
    { parent-id: u1, child-id: u3 }
  ))
```

#### ⚡ Batch Transfer Multiple NFTs
```clarity
(contract-call? .composable-nfts batch-transfer 
  (list 
    { token-id: u1, sender: tx-sender, recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM }
    { token-id: u2, sender: tx-sender, recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM }
  ))
```

#### ⚡ Batch Burn Multiple NFTs
```clarity
(contract-call? .composable-nfts batch-burn (list u1 u2 u3))
```

#### ⚡ Batch Permission Management
```clarity
(contract-call? .composable-nfts batch-approve-operators 
  (list 
    { token-id: u1, operator: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM }
    { token-id: u2, operator: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM }
  ))
```

### Royalty Management

#### 💎 Set NFT Royalty
```clarity
(contract-call? .composable-nfts set-token-royalty u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u500)
```
Sets royalty for NFT #1 at 5% (500 basis points, max 10%).

#### 💎 Update Royalty Recipient
```clarity
(contract-call? .composable-nfts update-royalty-recipient u1 'ST2PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### 💎 Update Royalty Percentage
```clarity
(contract-call? .composable-nfts update-royalty-percentage u1 u750)
```

#### 💰 Transfer with Royalty Payment
```clarity
(contract-call? .composable-nfts transfer-with-royalty 
  u1 
  tx-sender 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  u1000000)
```
Transfers NFT #1 for 1 STX, automatically calculates and distributes royalties.

#### 💎 Batch Set Royalties
```clarity
(contract-call? .composable-nfts batch-set-royalties 
  (list 
    { token-id: u1, recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, percentage: u500 }
    { token-id: u2, recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, percentage: u500 }
  ))
```

### Query Functions

#### 🔍 Get NFT Metadata
```clarity
(contract-call? .composable-nfts get-token-metadata u1)
```

#### 👥 Get NFT Children
```clarity
(contract-call? .composable-nfts get-token-children u1)
```

#### 👤 Get NFT Parent
```clarity
(contract-call? .composable-nfts get-token-parent u1)
```

#### 🏗️ Check Composition Status
```clarity
(contract-call? .composable-nfts is-token-composed u1)
```

#### 🔒 Check Lock Status
```clarity
(contract-call? .composable-nfts is-token-locked u1)
```

#### 📏 Get Composition Depth
```clarity
(contract-call? .composable-nfts get-composition-depth u1)
```

#### 🧮 Get Total Components
```clarity
(contract-call? .composable-nfts get-total-components u1)
```

#### 🔍 Check Permission Status
```clarity
(contract-call? .composable-nfts is-approved-operator u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### 🔍 Check Token-Specific Permission
```clarity
(contract-call? .composable-nfts is-approved-token-operator u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### 🔍 Check Global Permission
```clarity
(contract-call? .composable-nfts is-approved-global-operator tx-sender 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### ⚡ Batch Query Metadata
```clarity
(contract-call? .composable-nfts batch-get-metadata (list u1 u2 u3))
```

#### ⚡ Batch Query Composition
```clarity
(contract-call? .composable-nfts batch-get-composition (list u1 u2 u3))
```

#### ⚡ Batch Query Status
```clarity
(contract-call? .composable-nfts batch-get-status (list u1 u2 u3))
```

#### 💎 Get Royalty Info
```clarity
(contract-call? .composable-nfts get-token-royalty-info u1)
```

#### 💰 Calculate Royalty
```clarity
(contract-call? .composable-nfts calculate-royalty u1 u1000000)
```
Returns royalty amount for given price.

#### 📊 Get Creator Earnings
```clarity
(contract-call? .composable-nfts get-creator-earnings 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### 📈 Get Sale History
```clarity
(contract-call? .composable-nfts get-token-sale-history u1)
```

#### 📊 Get Sale Statistics
```clarity
(contract-call? .composable-nfts get-token-sale-stats u1)
```
Returns last price, total sales, volume, and average price.

#### 💎 Batch Get Earnings
```clarity
(contract-call? .composable-nfts batch-get-earnings 
  (list 'ST1... 'ST2... 'ST3...))
```

#### 📊 Batch Get Sale Stats
```clarity
(contract-call? .composable-nfts batch-get-sale-stats (list u1 u2 u3))
```

## 🏗️ Architecture

### Core Components

- **📦 NFT Storage**: Standard NFT implementation with metadata
- **🌳 Composition Maps**: Track parent-child relationships
- **🔐 Locking System**: Prevent unauthorized transfers of composed NFTs
- **📊 Analytics**: Calculate composition depth and component counts
- **🔑 Permission System**: Delegate composition rights without ownership transfer
- **⚡ Batch Processing**: Execute multiple operations efficiently in single transactions
- **💎 Royalty Engine**: Automated royalty distribution with revenue tracking

### Key Data Structures

- `token-metadata`: Stores NFT name, description, image, and creator
- `token-composition`: Tracks parent, children, and composition status
- `parent-child-relation`: Maps parent-child relationships
- `token-locks`: Tracks which tokens are locked due to composition
- `token-operators`: Maps token-specific composition permissions
- `global-operators`: Maps global composition permissions for all user's NFTs
- `token-royalties`: Stores royalty recipients and percentages per NFT
- `royalty-earnings`: Tracks cumulative earnings for each creator
- `token-sale-history`: Records price, volume, and transaction data

## 🔧 Development

### Testing

Run the test suite:
```bash
clarinet test
```

### Deployment

Deploy to testnet:
```bash
clarinet deploy --testnet
```

## 📋 Use Cases

- **🎮 Gaming**: Create upgradeable weapons with component parts
- **🎨 Digital Art**: Build layered artworks with composable elements  
- **🏆 Collectibles**: Create trading cards with attachable accessories
- **🏠 Virtual Worlds**: Build structures with modular components
- **📚 Educational**: Demonstrate nested data structures
- **🤝 Collaborative Creation**: Multiple artists working on shared compositions
- **🤖 Automated Systems**: Bots managing compositions for games or platforms
- **🏭 Mass Production**: Games creating thousands of NFTs efficiently
- **📈 Marketplace Operations**: Bulk trading and portfolio management
- **🎨 Professional Art Sales**: Artists earning perpetual royalties from resales
- **💼 Commercial Licensing**: Revenue sharing for business partnerships

## ⚠️ Important Notes

- Child NFTs are automatically locked when composed and cannot be transferred
- Only NFT owners can perform composition operations
- Maximum of 50 children per parent NFT
- Burned NFTs cannot have composed children
- Composition creates gas costs that scale with complexity
- Batch operations limited to 20 items per transaction for gas efficiency
- Batch operations fail atomically - if one item fails, entire batch reverts
- Royalty percentage capped at 10% (1000 basis points) to prevent abuse
- Royalties calculated in basis points (100 = 1%, 1000 = 10%)
- Sale history tracked automatically with transfer-with-royalty function

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

## 🌟 Examples

### Simple Composition
```
Parent NFT (ID: 1)
└── Child NFT (ID: 2)
```

### Complex Nested Structure
```
Root NFT (ID: 1)
├── Component A (ID: 2)
│   ├── Sub-component A1 (ID: 3)
│   └── Sub-component A2 (ID: 4)
└── Component B (ID: 5)
    └── Sub-component B1 (ID: 6)
```

Build amazing composable NFT experiences! 🚀✨
