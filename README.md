# BarterX - Tokenized Barter System

A decentralized digital barter platform built on Stacks blockchain using Clarity smart contracts. BarterX enables users to trade goods and services without traditional currency, using a tokenized system that facilitates fair and transparent exchanges.

## 🌟 Features

### Core Barter System
- **Digital Asset Creation**: Users can create digital representations of goods/services they want to trade
- **Barter Offers**: Create offers proposing exchanges between different assets
- **Automatic Matching**: Smart contract logic matches compatible barter requests
- **Escrow System**: Secure holding of assets during negotiation and completion
- **Multi-party Trades**: Support for complex exchanges involving multiple parties

### Reputation System
- **Trust Scores**: Track user reliability and successful trade completion rates
- **Feedback System**: Users can rate and review their trading partners
- **Reputation-based Matching**: Prioritize trades with highly-rated users
- **Dispute Resolution**: Community-driven resolution for trade conflicts

## 🏗️ Architecture

The BarterX system consists of two main smart contracts:

### 1. Barter Contract (`barter.clar`)
- Manages the core barter functionality
- Handles asset registration, offer creation, and trade execution
- Implements escrow and settlement mechanisms
- Tracks trade history and asset ownership

### 2. Reputation Contract (`reputation.clar`)
- Maintains user reputation scores and ratings
- Processes feedback and reviews
- Calculates trust metrics
- Manages dispute resolution processes

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js and npm/yarn

### Installation

1. Clone the repository:
```bash
git clone <your-repo-url>
cd BarterX
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## 📋 Usage Examples

### Creating a Barter Asset
```clarity
;; Register a laptop for trade
(contract-call? .barter create-asset "MacBook Pro 2021" "Excellent condition laptop for trade" u1000)
```

### Creating a Barter Offer
```clarity
;; Offer laptop in exchange for photography services
(contract-call? .barter create-offer u1 "Photography Services" "Wedding photography package" u800)
```

### Accepting an Offer
```clarity
;; Accept a barter offer
(contract-call? .barter accept-offer u1)
```

### Rating a Trade Partner
```clarity
;; Leave positive feedback after successful trade
(contract-call? .reputation rate-user 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u5 "Great trader, fast response")
```

## 🔧 Contract Functions

### Barter Contract
- `create-asset`: Register new tradeable asset
- `create-offer`: Propose barter exchange
- `accept-offer`: Accept existing barter offer
- `complete-trade`: Finalize successful exchange
- `cancel-offer`: Cancel pending offer
- `get-asset-info`: Retrieve asset details
- `get-offer-info`: Get offer information
- `get-user-assets`: List user's registered assets

### Reputation Contract
- `rate-user`: Leave rating for trade partner
- `get-user-reputation`: Retrieve user's reputation score
- `get-user-ratings`: Get all ratings for a user
- `report-dispute`: Report trading dispute
- `resolve-dispute`: Community dispute resolution

## 🛡️ Security Features

- **Asset Verification**: Ensures only asset owners can create offers
- **Escrow Protection**: Assets locked during trade negotiations
- **Reputation Gates**: Minimum reputation requirements for certain trades
- **Dispute Resolution**: Community-driven conflict resolution
- **Anti-spam**: Rate limiting on asset creation and offers

## 🎯 Use Cases

### Physical Goods Trading
- Electronics, books, furniture, collectibles
- Local community exchanges
- Bulk goods trading between businesses

### Service Exchanges
- Professional services (design, development, consulting)
- Skill sharing and tutoring
- Maintenance and repair services

### Digital Assets
- Software licenses
- Digital art and NFTs
- Online course access
- Subscription services

## 🔄 Trade Flow

1. **Asset Registration**: Users register items/services they want to trade
2. **Offer Creation**: Users create offers proposing exchanges
3. **Matching**: System matches compatible offers
4. **Negotiation**: Parties communicate and agree on terms
5. **Escrow**: Assets moved to secure escrow
6. **Exchange**: Physical/digital exchange occurs
7. **Completion**: Trade marked complete, assets transferred
8. **Rating**: Parties rate each other, reputation updated

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

Test individual contracts:
```bash
clarinet test tests/barter_test.ts
clarinet test tests/reputation_test.ts
```

## 📝 Smart Contract Specifications

### Data Structures
- **Asset**: id, owner, title, description, value-estimate, status
- **Offer**: id, creator, offered-asset, requested-item, status, created-at
- **Trade**: id, parties, assets, status, completion-time
- **Rating**: rater, rated-user, score, comment, timestamp

### Error Codes
- `ERR-NOT-AUTHORIZED (u100)`: User not authorized for action
- `ERR-ASSET-NOT-FOUND (u101)`: Referenced asset doesn't exist
- `ERR-OFFER-NOT-FOUND (u102)`: Referenced offer doesn't exist
- `ERR-INVALID-STATUS (u103)`: Invalid status for operation
- `ERR-INSUFFICIENT-REPUTATION (u104)`: User reputation too low

## 🛠️ Development

### Adding New Features
1. Update contract code in `contracts/` directory
2. Add corresponding tests in `tests/` directory  
3. Update documentation in README
4. Run `clarinet check` to validate syntax
5. Run full test suite before deployment

### Contract Deployment
```bash
clarinet deploy --network testnet
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🎉 Acknowledgments

- Stacks blockchain community
- Clarity language documentation
- Open source contributors

---

**BarterX** - Revolutionizing digital trading through decentralized barter systems! 🚀
