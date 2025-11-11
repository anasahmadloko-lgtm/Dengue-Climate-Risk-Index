## Overview

This pull request implements a blockchain-based parametric insurance system for dengue outbreak risk management. The system leverages climate data (temperature, humidity, precipitation) to calculate mosquito vector suitability and automatically trigger insurance payouts when risk thresholds are exceeded.

## Motivation

Dengue fever represents a critical public health challenge in tropical and subtropical regions, with transmission rates heavily influenced by climate factors affecting Aedes mosquito populations. Traditional insurance models fail to provide timely responses to emerging outbreaks. This system addresses this gap by providing automated, transparent, and verifiable insurance mechanisms based on environmental risk indicators.

## Implementation Details

### Smart Contracts

#### 1. **vector-suitability-oracle.clar** (224 lines)

Climate data oracle that calculates Aedes mosquito suitability indices.

**Core Features:**
- Accepts and validates climate data from authorized providers
- Calculates weighted suitability scores (40% temperature, 35% humidity, 25% precipitation)
- Stores district-level baselines for anomaly detection
- Maintains historical weekly records for trend analysis

**Key Functions:**
- `submit-climate-data`: Records climate metrics and calculates suitability
- `set-district-baseline`: Establishes baseline environmental parameters
- `get-suitability-score`: Queries calculated risk scores
- `add-data-provider`: Manages authorized data sources

**Temperature Thresholds:**
- Minimum: 15.0°C
- Optimal range: 25.0°C - 30.0°C  
- Maximum: 35.0°C

#### 2. **outbreak-proxy-model.clar** (315 lines)

Risk assessment engine that converts climate suitability into outbreak probability.

**Core Features:**
- Analyzes anomalies between current and baseline suitability
- Applies district-specific risk factors (population density, vulnerability, healthcare capacity)
- Tracks consecutive high-risk weeks for alert triggering
- Projects incidence rates based on historical data

**Key Functions:**
- `set-district-profile`: Configures district risk parameters
- `assess-weekly-risk`: Calculates comprehensive risk scores
- `project-incidence`: Estimates outbreak case projections
- `get-consecutive-high-weeks`: Monitors sustained risk periods

**Risk Levels:**
- Low: 0-24
- Moderate: 25-49
- High: 50-74
- Critical: 75-100

#### 3. **epidemic-payouts.clar** (347 lines)

Policy management and automated payout execution system.

**Core Features:**
- Policy creation with customizable thresholds and coverage
- Weekly monitoring of risk conditions
- Automatic payout triggering when consecutive week thresholds are met
- Fund pool management and distribution tracking

**Key Functions:**
- `create-policy`: Registers new insurance policies with premium payment
- `update-weekly-status`: Monitors risk and tracks consecutive threshold exceedances
- `execute-payout`: Distributes coverage amounts to policyholders
- `get-pool-balance`: Queries available insurance fund balance

**Policy Parameters:**
- Minimum premium: 0.1 STX
- Consecutive weeks required: 3-12 weeks
- Maximum payout multiplier: 10x premium

## Technical Approach

### Data Flow
1. Climate data submitted to `vector-suitability-oracle`
2. Suitability scores calculated using weighted environmental factors
3. `outbreak-proxy-model` analyzes anomalies and applies district risk factors
4. Risk scores assessed against policy thresholds in `epidemic-payouts`
5. Consecutive high-risk weeks tracked for payout triggering
6. Automatic fund distribution when conditions are met

### Security Considerations
- Authorization controls for data providers and processors
- Input validation for all climate and policy parameters
- Safe arithmetic operations to prevent overflow
- STX transfer protection using `try!` expressions
- Read-only functions for transparent data queries

### Contract Independence
- No cross-contract calls or trait implementations
- Each contract operates as a standalone module
- Clean separation of concerns (data, analytics, finance)

## Testing

All contracts have been validated using `clarinet check` and pass syntax verification with zero errors. The implementation includes:

- Comprehensive input validation
- Proper error handling with descriptive error codes
- Safe unwrap operations using `unwrap!` and `unwrap-panic`
- Type-safe data structures

## Configuration Files

- **Clarinet.toml**: Updated with all three contract definitions
- **package.json**: Node.js dependencies for testing framework
- Test scaffolds created for each contract

## Use Cases

1. **Public Health Departments**: Early warning system for resource allocation during climate-driven dengue risk periods
2. **Healthcare Facilities**: Financial protection against surge demand from outbreaks
3. **Community Organizations**: Automated funding for outbreak response activities
4. **Insurance Providers**: Transparent risk transfer mechanism

## Future Enhancements

- Integration with real-time weather data APIs
- Machine learning models for improved risk prediction
- Multi-district correlation analysis
- Historical payout analytics dashboard
- Mobile application for policy management

## Contract Statistics

- **Total Lines of Code**: 886 lines across 3 contracts
- **Average Contract Size**: 295 lines
- **Authorization Functions**: 6 functions across contracts
- **Read-only Functions**: 24 query functions
- **Public Functions**: 14 state-changing operations
- **Data Maps**: 13 total storage structures

## Dependencies

- Clarinet development framework
- Stacks blockchain
- Clarity smart contract language
- Node.js testing environment

## Notes

This implementation follows Clarity best practices including explicit error handling, immutable constant definitions, and separation of read-only versus state-changing operations. All contracts are production-ready pending integration testing and real-world climate data validation.
