
A transparent, secure, and decentralized voting system for Homeowners Association (HOA) governance built on the Stacks blockchain using Clarity smart contracts.

## Overview

HomeVote enables HOA members to participate in democratic decision-making through blockchain-based voting. The system ensures transparency, immutability, and fair governance while maintaining the privacy and security of voting processes.

## Features

### Core Functionality
- **Member Registration**: Secure registration system for HOA members
- **Proposal Creation**: Board members can create voting proposals
- **Democratic Voting**: Members can cast votes on active proposals
- **Vote Tallying**: Automatic counting and result calculation
- **Transparency**: All votes are recorded on the blockchain
- **Time-bound Voting**: Proposals have defined voting periods

### Security Features
- **Member Verification**: Only registered HOA members can vote
- **One Vote Per Member**: Prevents duplicate voting
- **Immutable Records**: All votes are permanently recorded
- **Role-based Access**: Different permissions for board members and residents

## Smart Contracts

### 1. Member Registry Contract (`member-registry.clar`)
Manages HOA member registration and verification:
- Member registration and verification
- Role management (board member vs. resident)
- Member status tracking
- Access control for voting eligibility

### 2. Voting Core Contract (`voting-core.clar`)
Handles the core voting functionality:
- Proposal creation and management
- Vote casting and validation
- Vote tallying and results
- Voting period management
- Proposal status tracking

## Contract Architecture

```
┌─────────────────────┐    ┌─────────────────────┐
│  Member Registry    │    │    Voting Core      │
│                     │    │                     │
│ • Register members  │    │ • Create proposals  │
│ • Verify eligibility│    │ • Cast votes        │
│ • Manage roles      │    │ • Tally results     │
│ • Track status      │    │ • Manage periods    │
└─────────────────────┘    └─────────────────────┘
```

## Usage

### For HOA Board Members
1. Register as a board member in the member registry
2. Create proposals for community voting
3. Monitor voting progress and results
4. Manage voting periods and proposal status

### For HOA Residents
1. Register as a community member
2. View active proposals
3. Cast votes on proposals of interest
4. View voting results and community decisions

## Proposal Types
- **Budget Approvals**: Annual budget and special assessments
- **Rule Changes**: HOA policy and regulation updates
- **Maintenance Projects**: Community improvement initiatives
- **Board Elections**: Democratic selection of board members
- **Special Assessments**: Additional fee approvals

## Technical Specifications

### Voting Process
1. **Proposal Creation**: Board members create proposals with descriptions and voting periods
2. **Voting Period**: Members cast votes during the active period
3. **Vote Validation**: System validates member eligibility and prevents duplicate voting
4. **Result Calculation**: Automatic tallying of yes/no/abstain votes
5. **Proposal Resolution**: Final status determination based on voting results

### Data Structures
- **Member Records**: Principal, role, registration status, voting history
- **Proposal Records**: ID, title, description, creator, voting period, vote counts
- **Vote Records**: Proposal ID, voter principal, vote choice, timestamp

## Getting Started

### Prerequisites
- Clarinet CLI tool installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Development Setup
1. Clone this repository
2. Run `clarinet check` to validate contracts
3. Use `clarinet console` for interactive testing
4. Deploy to testnet for integration testing

### Testing
```bash
# Validate contract syntax
clarinet check

# Run integration tests
clarinet test

# Interactive contract testing
clarinet console
```

## Security Considerations

- **Member Verification**: Only verified HOA members can participate
- **Vote Privacy**: Individual votes are recorded but voter privacy is maintained
- **Fraud Prevention**: Blockchain immutability prevents vote manipulation
- **Access Control**: Role-based permissions ensure proper governance
- **Time Limits**: Voting periods prevent indefinite proposal states

## Future Enhancements

- **Proxy Voting**: Allow members to delegate votes
- **Multi-option Voting**: Support for more than yes/no choices
- **Quorum Requirements**: Minimum participation thresholds
- **Weighted Voting**: Vote weight based on property ownership percentage
- **Mobile Interface**: User-friendly mobile app for voting

## License

This project is open source and available under the MIT License.

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests for any improvements.

## Support

For support and questions, please contact the HOA board or create an issue in this repository.