# Trade Credit Insurance Smart Contracts

## Overview

This pull request introduces a comprehensive Trade Credit Insurance system built on the Stacks blockchain using Clarity smart contracts. The system protects sellers against buyer default risks in trade transactions.

## Smart Contracts Implemented

### 1. `insurance-core.clar` (351 lines)
Core insurance functionality including:
- **Policy Management**: Create, activate, and manage insurance policies
- **Premium Processing**: Handle premium payments and escrow
- **Risk Assessment**: Track buyer statistics and risk scoring
- **Authorization Controls**: Owner-only administrative functions
- **Emergency Functions**: Pause mechanism and emergency withdrawals

**Key Features:**
- Configurable coverage amounts (0.01 - 10 STX)
- Flexible policy durations (1-365 days)
- Automated buyer risk tracking
- Premium escrow system
- Platform fee structure (1%)

### 2. `claims-processor.clar` (409 lines)
Advanced claims processing and dispute resolution:
- **Claims Submission**: Submit and validate insurance claims
- **Evidence Management**: Store and manage claim evidence
- **Automated Payouts**: Process approved claims with fee deduction
- **Dispute System**: Handle claim disputes within time windows
- **Review Management**: Authorized reviewer system

**Key Features:**
- Auto-approval for small claims (< 0.05 STX)
- Processing fee structure (2%)
- 7-day dispute window
- Evidence documentation system
- Multi-level authorization

## Technical Implementation

### Security Features
- Comprehensive input validation
- Authorization checks on all critical functions
- Time-based operations using block height
- Emergency pause functionality
- Protected administrative functions

### Data Management
- Efficient mapping structures for policies, claims, and user data
- Buyer statistics tracking and risk scoring
- Historical transaction records
- Evidence storage system

### Integration
- Cross-contract communication between insurance core and claims processor
- Standardized error handling
- Consistent status management
- Event tracking and statistics

## Testing & Validation

✅ **Contract Syntax Check**: All contracts pass `clarinet check` validation  
✅ **Type Safety**: Proper Clarity type usage throughout  
✅ **Error Handling**: Comprehensive error codes and validation  
✅ **Security**: Authorization and input validation implemented  

## Code Quality

- **Total Lines**: 760+ lines of well-documented Clarity code
- **Functions**: 30+ public and private functions
- **Data Maps**: 10+ efficient data structures
- **Constants**: Comprehensive configuration constants
- **Comments**: Extensive inline documentation

## Business Logic

The system handles the complete trade credit insurance lifecycle:

1. **Policy Creation**: Sellers create policies for specific buyers and transactions
2. **Premium Payment**: Sellers pay premiums to activate coverage
3. **Claims Processing**: Handle payment defaults with evidence submission
4. **Dispute Resolution**: Time-bound dispute system for fairness
5. **Automated Payouts**: Efficient claim settlement with fee deduction

## Configuration

- Maximum coverage: 10 STX per policy
- Maximum policy duration: 365 days
- Platform fee: 1% of premium
- Processing fee: 2% of claim amount
- Auto-approval threshold: 0.05 STX
- Dispute period: 7 days (1008 blocks)

## Future Enhancements

The modular design allows for future improvements:
- Integration with external credit scoring APIs
- Multi-currency support
- Advanced risk assessment algorithms
- Automated premium pricing
- Insurance pool management

This implementation provides a solid foundation for decentralized trade credit insurance on the Stacks blockchain, offering transparent, automated, and secure protection for trade transactions.
