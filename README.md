# WasteLess - Food Waste Marketplace

A decentralized food waste marketplace built on Stacks blockchain that incentivizes food redistribution through token rewards.

## Overview

WasteLess is a smart contract system that connects food providers (restaurants, grocery stores, cafes) with food receivers (food banks, shelters, individuals) to reduce food waste while providing token-based incentives for participation.

## Features

### Core Functionality
- **Food Listing**: Providers can list surplus food with expiration details
- **Food Claims**: Receivers can claim available food items
- **Token Rewards**: Automatic WLT (WasteLess Token) distribution for verified donations
- **Reputation System**: Track provider and receiver activity
- **Expiration Management**: Automatic handling of expired food listings

### Smart Contracts
1. **waste-marketplace.clar** - Main marketplace logic for food listings and claims
2. **waste-token.clar** - SIP-010 compatible token for reward distribution

## How It Works

1. **Provider Registration**: Food providers register and deposit collateral
2. **Food Listing**: Providers list surplus food with quantity, expiration, and pickup details
3. **Food Discovery**: Receivers browse available food listings
4. **Claiming Process**: Receivers claim food items they can pick up
5. **Verification**: System tracks successful pickups and donations
6. **Rewards Distribution**: Automatic WLT token distribution to both parties

## Token Economics

- **WLT (WasteLess Token)**: Native utility token for the ecosystem
- **Provider Rewards**: Earn tokens for successful food donations
- **Receiver Incentives**: Small rewards for active participation
- **Reputation Bonuses**: Additional rewards for consistent users

## Technical Architecture

### Marketplace Contract
- Food item management with struct-based storage
- Time-based expiration handling
- Automated reward distribution
- Provider/receiver reputation tracking

### Token Contract
- SIP-010 standard compliance
- Mintable supply for reward distribution
- Transfer restrictions for security
- Administrative controls for system management

## Getting Started

### Prerequisites
- Clarinet development environment
- Node.js and npm for testing
- Stacks wallet for interaction

### Installation
```bash
git clone <repository-url>
cd WasteLess
npm install
```

### Testing
```bash
clarinet check
npm test
```

## Contributing

We welcome contributions to improve the WasteLess ecosystem. Please follow our contribution guidelines and ensure all tests pass before submitting pull requests.

## License

MIT License - see LICENSE file for details.

## Contact

For questions or support, please create an issue in this repository.
