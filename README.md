# Public Transport Ticketing System

A blockchain-based smart contract system for managing public transport tickets on the Stacks blockchain using Clarity.

## Overview

This system provides a decentralized solution for public transport ticketing, allowing users to purchase, validate, and manage transport tickets securely on the blockchain. The system includes features for ticket sales, validation, pricing management, and usage tracking.

## Features

### Core Functionality
- **Ticket Purchase**: Users can buy transport tickets with flexible pricing
- **Ticket Validation**: Validators can verify and activate tickets
- **Route Management**: Support for different transport routes and pricing
- **Usage Tracking**: Monitor ticket usage and validate authenticity
- **Admin Controls**: Administrative functions for system management

### Smart Contracts
- **Ticketing Contract**: Core contract handling ticket operations
- **Validation Contract**: Manages ticket validation and usage verification

## Architecture

The system consists of two main smart contracts:

1. **Ticketing Contract** (`ticketing.clar`)
   - Handles ticket creation and purchases
   - Manages route information and pricing
   - Tracks ticket ownership and transfers
   - Provides administrative functions

2. **Validation Contract** (`validation.clar`)
   - Validates tickets for transport use
   - Tracks ticket usage history
   - Manages validator permissions
   - Handles ticket expiration logic

## Key Benefits

- **Transparency**: All transactions are recorded on the blockchain
- **Security**: Immutable ticket records prevent fraud
- **Efficiency**: Automated validation reduces manual processing
- **Accessibility**: Blockchain-based system accessible globally
- **Cost-Effective**: Reduced intermediary costs

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd public-transport-ticketing
npm install
```

### Testing
```bash
clarinet check
npm test
```

## Usage Examples

### Purchasing a Ticket
Users can purchase tickets by calling the ticketing contract with route information and payment.

### Validating a Ticket
Transport validators can verify tickets using the validation contract to ensure authenticity and validity.

### Administrative Functions
System administrators can update routes, pricing, and manage validator permissions.

## Security Features

- Input validation on all contract functions
- Access control for administrative functions
- Ticket expiration mechanisms
- Anti-fraud validation checks

## Development

This project uses Clarinet for Clarity smart contract development and testing. The contracts are designed to be simple, secure, and efficient while providing all necessary functionality for a public transport ticketing system.

## License

MIT License - see LICENSE file for details.
