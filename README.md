# Trade Credit Insurance - Smart Contract System 🗂️ Shield

A comprehensive Trade Credit Insurance smart contract system built on the Stacks blockchain using Clarity. This system protects sellers against buyer default risks in trade transactions.

## Overview

Trade Credit Insurance is a financial product that protects businesses against the risk of non-payment by their customers. This smart contract implementation provides:

- **Policy Management**: Create and manage insurance policies for trade transactions
- **Claims Processing**: Handle insurance claims for defaulted payments
- **Risk Assessment**: Evaluate and price insurance premiums based on buyer creditworthiness
- **Automated Payouts**: Process claims and distribute insurance payouts automatically

## Key Features

### 🛡️ **Policy Creation & Management**
- Sellers can create insurance policies for specific trade transactions
- Customizable coverage amounts and premium rates
- Policy expiration and renewal mechanisms
- Support for multiple currencies and trade terms

### 📋 **Claims Processing**
- Streamlined claims submission process
- Automated verification and validation
- Time-bound claims processing
- Transparent payout mechanisms

### 💰 **Premium & Payout System**
- Dynamic premium calculation based on risk factors
- Secure premium collection and escrow
- Automated insurance payouts upon valid claims
- Fee structure for platform sustainability

### 🔍 **Risk Management**
- Buyer creditworthiness tracking
- Historical performance analytics
- Risk-based premium adjustments
- Maximum coverage limits per buyer

## Smart Contract Architecture

The system consists of two main contracts:

1. **`insurance-core.clar`** - Core insurance functionality including policy creation, premium collection, and basic operations
2. **`claims-processor.clar`** - Advanced claims processing, payout calculations, and dispute resolution

## Contract Functions

### Insurance Core Contract
- `create-policy` - Create new insurance policy
- `pay-premium` - Pay insurance premium
- `get-policy-info` - Retrieve policy details
- `update-policy-status` - Update policy status
- `cancel-policy` - Cancel active policy

### Claims Processor Contract  
- `submit-claim` - Submit insurance claim
- `process-claim` - Process and validate claim
- `approve-payout` - Approve insurance payout
- `dispute-claim` - Handle claim disputes
- `get-claim-status` - Check claim status

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js for running tests
- Stacks wallet for interaction

### Installation

1. Clone the repository:
   \`\`\`bash
   git clone https://github.com/runzinetwork-afk/trade-credit-insurance.git
   cd trade-credit-insurance
   \`\`\`

2. Install dependencies:
   \`\`\`bash
   npm install
   \`\`\`

3. Check contract syntax:
   \`\`\`bash
   clarinet check
   \`\`\`

4. Run tests:
   \`\`\`bash
   npm test
   \`\`\`

## Usage Examples

### Creating an Insurance Policy
\`\`\`clarity
(contract-call? .insurance-core create-policy 
  'ST1BUYER123 ;; buyer principal
  u100000     ;; coverage amount (in microSTX)
  u30         ;; policy duration (days)
  u5000       ;; premium amount
  "INV-2024-001") ;; invoice reference
\`\`\`

### Submitting a Claim
\`\`\`clarity
(contract-call? .claims-processor submit-claim
  u1          ;; policy-id
  u80000      ;; claim amount
  "Payment overdue by 60 days") ;; claim reason
\`\`\`

## Testing

The project includes comprehensive test suites covering:
- Policy creation and management
- Premium payment workflows
- Claims submission and processing
- Edge cases and error handling
- Integration between contracts

Run tests with:
\`\`\`bash
npm test
\`\`\`

## Security Considerations

- All financial operations include proper authorization checks
- Premium and payout calculations are mathematically verified
- Time-based operations use block height for consistency
- Input validation prevents common attack vectors
- Emergency pause functionality for critical situations

## Contributing

1. Fork the repository
2. Create a feature branch (\`git checkout -b feature/amazing-feature\`)
3. Commit your changes (\`git commit -m 'Add amazing feature'\`)
4. Push to the branch (\`git push origin feature/amazing-feature\`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions, issues, or support:
- Create an issue on GitHub
- Contact the development team
- Review the documentation

---

**Disclaimer**: This smart contract system is for educational and demonstration purposes. Always conduct thorough testing and audits before deploying to mainnet with real funds.
