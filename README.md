
A decentralized autonomous organization built on Stacks blockchain that enables community members to pool funds and issue rotating micro-loans through on-chain voting mechanisms.

## Overview

The Community Micro-Loan DAO allows members to:
- Join the DAO by contributing funds to the pool
- Propose loan applications with specified amounts and repayment terms
- Vote on active loan proposals using their voting power
- Receive micro-loans if proposals are approved
- Repay loans with interest that gets distributed back to the pool
- Withdraw their proportional share from the pool when not participating in active loans

## Key Features

### Member Management
- Members join by depositing STX tokens to the shared pool
- Voting power is proportional to the member's contribution
- Track individual member balances and participation status

### Loan Proposals
- Any member can submit a loan application
- Proposals include loan amount, repayment period, and interest rate
- Proposals have a voting period before approval or rejection

### Voting Mechanism
- One member, one vote system
- Proposals require majority approval to pass
- Vote tallying happens on-chain with transparent results
- Members cannot vote on their own proposals

### Loan Management
- Approved loans are disbursed automatically
- Repayments are tracked with due dates
- Late payments incur penalties
- Interest collected benefits all pool members

### Treasury Operations
- Transparent tracking of total pool funds
- Interest distribution proportional to member stakes
- Emergency pause functionality for DAO protection

## Smart Contract Structure

The contract implements:
- Member registration and deposit tracking
- Proposal creation and lifecycle management
- Voting logic with approval thresholds
- Loan disbursement and repayment processing
- Interest calculation and distribution
- Access control and validation checks

## Technical Details

- **Language**: Clarity
- **Platform**: Stacks Blockchain
- **Token**: STX

## Security Considerations

- No external contract calls for reduced attack surface
- Built-in checks for double-voting prevention
- Loan amount limits to protect the pool
- Time-based validations for proposals and repayments

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet check
```

### Testing

```bash
clarinet test
```

## Usage

1. Deploy the contract to initialize the DAO
2. Members deposit funds to join
3. Submit loan proposals with required parameters
4. Vote on active proposals during voting period
5. Approved borrowers receive funds
6. Borrowers repay with interest
7. Members can withdraw when no active loans

## Contract Functions

### Public Functions
- `join-dao`: Deposit funds and become a member
- `propose-loan`: Submit a new loan application
- `vote-on-proposal`: Cast vote for or against a proposal
- `disburse-loan`: Execute approved loan transfer
- `repay-loan`: Make loan repayment with interest
- `withdraw-funds`: Remove funds from the pool
- `distribute-interest`: Allocate collected interest to members

### Read-Only Functions
- `get-member-info`: Retrieve member details
- `get-proposal-details`: View proposal information
- `get-loan-status`: Check loan repayment status
- `get-pool-balance`: View total treasury amount
- `get-voting-power`: Calculate member's voting weight

## Development

Built with best practices for Clarity development:
- Clear separation of concerns
- Comprehensive input validation
- Transparent state management
- Gas-efficient operations

## License

MIT
