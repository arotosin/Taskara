# Taskara Smart Contract

A decentralized smart contract built on the Stacks blockchain for managing freelance gig payments between clients and freelancers. This contract provides a secure, transparent, and automated way to handle project rates, work submissions, and payments.

## Overview

The Taskara smart contract facilitates trustless interactions between clients and freelancers by:

- Managing freelancer profiles and project rates
- Tracking work sessions and hours completed
- Handling secure payments in STX tokens
- Providing transparent payment history
- Enabling client fund management

## Features

### Core Functionality
- **Freelancer Onboarding**: Clients can onboard freelancers with specific project rates
- **Work Session Management**: Freelancers can submit completed work hours
- **Automated Payment Calculation**: Payments are calculated based on hours × rate
- **Secure Fund Management**: Clients deposit funds that are held in escrow
- **Payment Processing**: Secure STX transfers upon work completion
- **Profile Management**: Suspend/reactivate freelancers as needed

### Security Features
- **Access Control**: Role-based permissions for clients and freelancers
- **Emergency Controls**: Platform halt/restore functionality for administrators
- **Fund Protection**: Escrow system prevents payment disputes
- **Duplicate Prevention**: Protection against double payments and entries

## Architecture

### Data Storage
The contract uses Stacks blockchain data maps to store:
- **Freelancer Profiles**: Project rates, payment history, availability status
- **Gig Sessions**: Individual work sessions with timestamps and payment details
- **Client Wallets**: Fund balances for each client
- **Gig Tracking**: Session counters for each freelancer

### Access Control
- **Contract Admin**: Can halt/restore platform operations
- **Clients**: Can onboard freelancers, process payments, manage rates
- **Freelancers**: Can submit work hours and receive payments

## Installation & Deployment

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) for local development
- [Stacks Wallet](https://www.hiro.so/wallet) for mainnet/testnet deployment
- STX tokens for gas fees

### Local Development
```bash
# Clone the repository
git clone <repository-url>
cd freelance-gig-manager

# Initialize Clarinet project (if not already done)
clarinet new freelance-gig-manager
cd freelance-gig-manager

# Add the contract file
# Copy the contract code to contracts/freelance-gig-manager.clar

# Check syntax
clarinet check

# Run tests
clarinet test
```

### Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Guide

### For Clients

#### 1. Onboard a Freelancer
```clarity
(contract-call? .freelance-gig-manager onboard-freelancer 'SP1FREELANCER123 u50)
;; Onboards freelancer with 50 STX per hour rate
```

#### 2. Add Funds to Your Wallet
```clarity
(contract-call? .freelance-gig-manager add-client-funds u1000)
;; Deposits 1000 STX to your client wallet
```

#### 3. Process Payment for Completed Work
```clarity
(contract-call? .freelance-gig-manager process-payment 'SP1FREELANCER123 u1)
;; Pays freelancer for gig ID 1
```

#### 4. Manage Freelancer Status
```clarity
;; Suspend freelancer
(contract-call? .freelance-gig-manager suspend-freelancer 'SP1FREELANCER123)

;; Reactivate freelancer
(contract-call? .freelance-gig-manager reactivate-freelancer 'SP1FREELANCER123)
```

### For Freelancers

#### 1. Submit Completed Work
```clarity
(contract-call? .freelance-gig-manager submit-gig-hours u8)
;; Submits 8 hours of completed work
```

#### 2. Check Your Profile
```clarity
(contract-call? .freelance-gig-manager get-freelancer-profile tx-sender)
;; Returns your freelancer profile data
```

## Function Reference

### Public Functions

#### Client Functions
- `onboard-freelancer(freelancer: principal, project-rate: uint)` - Onboard a new freelancer
- `adjust-project-rate(freelancer: principal, updated-rate: uint)` - Update freelancer's hourly rate
- `add-client-funds(amount: uint)` - Deposit STX into client wallet
- `process-payment(freelancer: principal, gig-id: uint)` - Pay freelancer for completed gig
- `suspend-freelancer(freelancer: principal)` - Suspend freelancer
- `reactivate-freelancer(freelancer: principal)` - Reactivate freelancer
- `withdraw-client-funds(amount: uint)` - Withdraw unused funds

#### Freelancer Functions
- `submit-gig-hours(duration: uint)` - Submit completed work hours

#### Admin Functions
- `halt-platform()` - Emergency platform shutdown
- `restore-platform()` - Restore platform operations

### Read-Only Functions
- `get-freelancer-profile(freelancer: principal)` - Get freelancer details
- `get-gig-details(freelancer: principal, gig-id: uint)` - Get specific gig information
- `get-client-funds(client: principal)` - Check client wallet balance
- `is-platform-operational()` - Check platform status
- `calculate-gig-payment(project-rate: uint, duration: uint)` - Calculate payment amount

## Data Structures

### Freelancer Profile
```clarity
{
    client: principal,              ;; Associated client
    project-rate: uint,             ;; STX per hour
    total-hours-completed: uint,    ;; Lifetime hours worked
    total-payments-received: uint,  ;; Lifetime STX received
    last-payout-block: uint,       ;; Last payment block height
    available: bool                ;; Active status
}
```

### Gig Session
```clarity
{
    start-timestamp: uint,    ;; Block height when submitted
    end-timestamp: uint,      ;; Block height when submitted
    duration-hours: uint,     ;; Hours worked
    payment-due: uint,        ;; STX amount owed
    completed: bool          ;; Payment status
}
```

### Client Wallet
```clarity
{
    funds: uint    ;; Available STX balance
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u200 | `err-admin-only` | Operation requires admin privileges |
| u201 | `err-gig-not-found` | Freelancer or gig not found |
| u202 | `err-access-denied` | Insufficient permissions |
| u203 | `err-invalid-rate` | Invalid rate or amount |
| u204 | `err-low-funds` | Insufficient funds |
| u205 | `err-duplicate-entry` | Entry already exists |
| u206 | `err-invalid-duration` | Invalid work duration |
| u207 | `err-transaction-failed` | STX transfer failed |

## Security Considerations

### Best Practices
1. **Always verify freelancer profiles** before processing payments
2. **Maintain adequate fund balances** to avoid payment failures
3. **Monitor gig submissions** for accuracy
4. **Use the emergency halt function** if suspicious activity is detected

### Known Limitations
- Contract admin has emergency control powers
- No built-in dispute resolution mechanism
- Payment calculations are simple (rate × hours)
- No partial payment functionality

### Audit Recommendations
- Regular security audits of contract logic
- Monitoring of large fund movements
- Testing of all edge cases
- Verification of access control mechanisms

## Testing

### Unit Tests
Create comprehensive tests for:
- Freelancer onboarding and management
- Payment processing and fund transfers
- Access control and permissions
- Error handling and edge cases

### Integration Tests
- End-to-end workflow testing
- Multi-user scenario testing
- Platform halt/restore functionality
- Fund management operations

### Example Test Structure
```clarity
;; Test freelancer onboarding
(define-public (test-onboard-freelancer)
    (let ((result (contract-call? .freelance-gig-manager 
                   onboard-freelancer 'SP1TEST123 u25)))
        (asserts! (is-ok result) (err u1))
        (ok true)
    )
)
```

## Contributing

### Development Setup
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add comprehensive tests
5. Submit a pull request

### Code Style
- Follow Clarity best practices
- Use descriptive variable names
- Add comments for complex logic
- Maintain consistent indentation

### Pull Request Guidelines
- Include test coverage for new features
- Update documentation as needed
- Follow semantic versioning for releases
- Provide clear commit messages