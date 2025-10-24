## Summary

This pull request introduces the Community Timebank Network smart contracts, implementing a time-based local exchange system where community members trade services using time credits. The system promotes equality by valuing all time equally—one hour of service equals one time credit, regardless of the service type.

## Changes

### Member Skills Directory Contract

The `member-skills-directory.clar` contract provides comprehensive member profile and skills management:

- **Member Registration & Profiles**: Complete member onboarding with name, bio, verification status, and background check tracking
- **Skills Management**: Members can add and manage service offerings with categories, certifications, and hourly availability
- **Service Categories**: Organized taxonomy with requirements for background checks and insurance
- **Certifications & Training**: Track professional certifications with issuing authorities and expiration dates
- **Accessibility Support**: Comprehensive accommodations including mobility, communication preferences, and special requirements
- **Rating System**: Peer-based quality ratings with reviews and aggregate scoring
- **Availability Scheduling**: Day-by-day availability management with time slots and hour limits
- **Administrative Functions**: Owner-controlled verification and background check approval

### Time Credit Ledger Contract

The `time-credit-ledger.clar` contract manages the time credit economy:

- **Credit Balance Tracking**: Maintains earned, spent, and balance records for each member
- **Service Transactions**: Complete lifecycle management from scheduling to completion with dual confirmation
- **Dispute Resolution**: Fair dispute system with owner-mediated resolution
- **Credit Transfers**: Direct peer-to-peer credit transfers with reason tracking
- **Community Projects**: Special allocation system for community-wide initiatives
- **Seasonal Adjustments**: Configurable multipliers to address varying community needs
- **Transaction Verification**: Multi-party service completion verification
- **Balance Management**: Ensures zero-sum economy across the network

## Key Features

- **Equal Time Value**: One hour equals one credit, fostering community equality
- **Balanced Exchange**: Total credits earned must equal total credits spent network-wide
- **Quality Assurance**: Peer rating system and dispute resolution mechanisms
- **Accessibility First**: Built-in accommodation tracking for inclusive participation
- **Professional Support**: Certification verification for specialized services
- **Community Focus**: Special project coordination and seasonal adjustment capabilities

## Technical Implementation

- 420 lines in member-skills-directory contract
- 492 lines in time-credit-ledger contract  
- Clean Clarity syntax with proper error handling
- No cross-contract calls or trait dependencies
- Comprehensive data structures for member profiles, transactions, and ratings
- Owner-controlled administrative functions for trust and safety

## Testing

Both contracts pass `clarinet check` validation successfully.

## Impact

This implementation creates the foundation for a community-driven mutual aid network that reduces economic inequality and promotes social connection through shared time and resources. By valuing all contributions equally, the system empowers community members to access services regardless of financial status while building social capital and resilience.
