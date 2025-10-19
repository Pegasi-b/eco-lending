# Eco-Lending

A decentralized lending and borrowing platform for carbon credits built on the Stacks blockchain using Clarity smart contracts. This platform enables carbon credit holders to lend their credits and earn interest, while borrowers can access carbon credits by providing STX collateral.

## Overview

Eco-Lending creates a marketplace for carbon credit liquidity, allowing environmental projects and businesses to access carbon credits without immediate purchase while providing yield opportunities for carbon credit holders. The platform uses over-collateralization to protect lenders and includes automated liquidation mechanisms for defaulted loans.

## Features

- **Carbon Credit Deposits**: Lenders can deposit carbon credits into a lending pool
- **Collateralized Borrowing**: Borrowers can access carbon credits by providing 150% STX collateral
- **Interest-Bearing Loans**: Customizable interest rates negotiated through loan terms
- **Automated Liquidation**: Lenders can liquidate defaulted loans to recover collateral
- **Platform Fee System**: Configurable platform fees (default 2%) on interest payments
- **User Statistics Tracking**: Comprehensive tracking of lending and borrowing activity
- **Loan Management**: Full lifecycle management from request to repayment or liquidation

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity (Version 3)
- **Epoch**: Latest

### Key Parameters
- **Collateral Ratio**: 150% (1.5 STX per carbon credit borrowed)
- **Platform Fee**: 2% (configurable, max 10%)
- **Maximum Loans per User**: 100
- **Interest Rate**: Specified in basis points (e.g., 500 = 5%)

### Contract Constants
- `contract-owner`: Contract deployer address
- `collateral-ratio`: 150 (150%)
- `ratio-base`: 100
- `platform-fee-rate`: 2 (2%)

### Error Codes
- `u100`: Owner only operation
- `u101`: Resource not found
- `u102`: Insufficient balance
- `u103`: Insufficient collateral
- `u104`: Resource already exists
- `u105`: Loan not active
- `u106`: Unauthorized operation
- `u107`: Invalid amount
- `u108`: Loan not defaulted

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (v14 or higher)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd eco-lending
```

2. Navigate to the contract directory:
```bash
cd eco-lending_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet --version
```

### Running Tests

```bash
clarinet test
```

### Local Development

Start a local Clarinet console:
```bash
clarinet console
```

## Usage Examples

### For Lenders

#### Deposit Carbon Credits
```clarity
(contract-call? .eco-lending deposit-carbon-credits u1000)
```
Deposits 1,000 carbon credits into the lending pool.

#### Withdraw Carbon Credits
```clarity
(contract-call? .eco-lending withdraw-carbon-credits u500)
```
Withdraws 500 carbon credits from the lending pool.

#### Check Deposit Balance
```clarity
(contract-call? .eco-lending get-lender-deposit tx-sender)
```

#### Liquidate Defaulted Loan
```clarity
(contract-call? .eco-lending liquidate-loan u1)
```
Liquidates loan #1 if it has passed its repayment deadline.

### For Borrowers

#### Request a Loan
```clarity
(contract-call? .eco-lending request-loan u100 u500 u1000)
```
Requests to borrow 100 carbon credits at 5% interest (500 basis points) for 1,000 blocks.
Automatically transfers required STX collateral (150 STX for 100 credits).

#### Repay a Loan
```clarity
(contract-call? .eco-lending repay-loan u1)
```
Repays loan #1, returns collateral, and pays interest to lender.

#### Calculate Required Collateral
```clarity
(contract-call? .eco-lending calculate-required-collateral u100)
```
Returns the STX collateral required to borrow 100 carbon credits (150 STX).

### Administrative Functions

#### Set Platform Fee
```clarity
(contract-call? .eco-lending set-platform-fee u3)
```
Updates the platform fee to 3% (owner only).

### Query Functions

#### Get Loan Details
```clarity
(contract-call? .eco-lending get-loan u1)
```

#### Get User Statistics
```clarity
(contract-call? .eco-lending get-user-stats 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### Get Total Pool Size
```clarity
(contract-call? .eco-lending get-total-pool)
```

#### Get User's Loan IDs
```clarity
(contract-call? .eco-lending get-user-loans tx-sender)
```

#### Get Platform Fee Rate
```clarity
(contract-call? .eco-lending get-platform-fee-rate)
```

## Contract Functions Documentation

### Public Functions

#### `deposit-carbon-credits`
**Parameters**: `(amount uint)`
**Returns**: `(response uint uint)`
**Description**: Allows lenders to deposit carbon credits into the lending pool. Updates lender statistics and total pool size.

#### `withdraw-carbon-credits`
**Parameters**: `(amount uint)`
**Returns**: `(response uint uint)`
**Description**: Allows lenders to withdraw their available carbon credits from the pool. Fails if insufficient balance.

#### `request-loan`
**Parameters**: `(carbon-credits uint) (interest-rate uint) (duration-blocks uint)`
**Returns**: `(response uint uint)`
**Description**: Allows borrowers to request a loan by specifying the amount of carbon credits, interest rate (in basis points), and loan duration. Automatically transfers the required STX collateral from the borrower to the contract.

#### `repay-loan`
**Parameters**: `(loan-id uint)`
**Returns**: `(response bool uint)`
**Description**: Allows borrowers to repay their loan. Returns carbon credits to lender's pool, returns collateral to borrower, and distributes interest payment (minus platform fee).

#### `liquidate-loan`
**Parameters**: `(loan-id uint)`
**Returns**: `(response bool uint)`
**Description**: Allows lenders to liquidate defaulted loans (loans past their repayment deadline). Transfers the collateral to the lender.

#### `set-platform-fee`
**Parameters**: `(new-fee uint)`
**Returns**: `(response bool uint)`
**Description**: Owner-only function to update the platform fee rate. Maximum allowed fee is 10%.

### Read-Only Functions

#### `get-lender-deposit`
**Parameters**: `(lender principal)`
**Returns**: `(response {amount: uint} uint)`
**Description**: Returns the carbon credit balance for a specific lender.

#### `get-loan`
**Parameters**: `(loan-id uint)`
**Returns**: `(response (optional loan-details) uint)`
**Description**: Returns complete details for a specific loan.

#### `get-user-stats`
**Parameters**: `(user principal)`
**Returns**: `(response {total-lent: uint, total-borrowed: uint, active-loans: uint} uint)`
**Description**: Returns cumulative statistics for a user's lending and borrowing activity.

#### `get-total-pool`
**Parameters**: None
**Returns**: `(response uint uint)`
**Description**: Returns the total carbon credits available in the lending pool.

#### `get-platform-fee-rate`
**Parameters**: None
**Returns**: `(response uint uint)`
**Description**: Returns the current platform fee rate percentage.

#### `calculate-required-collateral`
**Parameters**: `(carbon-credits uint)`
**Returns**: `uint`
**Description**: Calculates the STX collateral required for a given amount of carbon credits (150% collateralization).

#### `is-loan-defaulted`
**Parameters**: `(loan loan-details)`
**Returns**: `bool`
**Description**: Checks if a loan has passed its repayment deadline.

#### `get-user-loans`
**Parameters**: `(user principal)`
**Returns**: `(response (list 100 uint) uint)`
**Description**: Returns a list of loan IDs associated with a user.

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `eco-lending_contract/settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `eco-lending_contract/settings/Mainnet.toml`

2. Review the deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment

After deployment, you should:
1. Verify the contract on a Stacks explorer
2. Set the initial platform fee (if different from default 2%)
3. Test all functions with small amounts first
4. Monitor the contract for the first few transactions

## Security Notes

### Collateralization
- The contract uses a 150% collateralization ratio to protect lenders from price volatility
- Borrowers must provide 1.5 STX for every carbon credit borrowed
- Lenders can liquidate defaulted loans to recover value

### Access Controls
- Only the contract owner can modify the platform fee
- Only borrowers can repay their own loans
- Only the designated lender for a loan can liquidate it
- Lenders can only withdraw their available (unlent) carbon credits

### Known Limitations
- The lender selection mechanism is simplified (uses contract owner as default lender)
- Production implementations should use a pool-based lending system with distributed risk
- Maximum of 100 loans per user
- No partial repayment mechanism (loans must be repaid in full)
- Interest is calculated at loan creation, not accrued over time

### Best Practices
- Always verify collateral requirements before requesting a loan
- Monitor loan deadlines to avoid liquidation
- Test contract interactions on testnet before mainnet use
- Keep private keys secure and use hardware wallets for large transactions
- Verify all transaction parameters before signing

### Audit Recommendations
Before production use, consider:
- Professional smart contract audit
- Economic model review
- Stress testing with various market conditions
- Review of edge cases and error handling
- Assessment of reentrancy and overflow risks

## Data Structures

### Loan Structure
```clarity
{
  borrower: principal,
  lender: principal,
  carbon-credits-borrowed: uint,
  collateral-amount: uint,
  interest-rate: uint,
  start-block: uint,
  duration-blocks: uint,
  is-active: bool,
  is-repaid: bool
}
```

### User Statistics
```clarity
{
  total-lent: uint,
  total-borrowed: uint,
  active-loans: uint
}
```

### Lender Deposit
```clarity
{
  amount: uint
}
```

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## License

This project's license should be specified by the repository owner.

## Support

For questions, issues, or feature requests, please open an issue on the project repository.

## Disclaimer

This smart contract is provided as-is. Users should conduct their own due diligence and security audits before using this contract with real assets. The developers assume no liability for any losses incurred through the use of this contract.
