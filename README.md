# Dengue Climate Risk Index

## Overview

The Dengue Climate Risk Index is a parametric public health insurance system built on the Stacks blockchain using Clarity smart contracts. This project provides automated coverage linked to mosquito vector suitability derived from environmental factors such as heat and humidity.

## Problem Statement

Dengue fever poses a significant public health threat in tropical and subtropical regions. The disease transmission is heavily influenced by climate factors that affect the Aedes mosquito population. Traditional insurance models struggle to provide timely responses to emerging outbreaks, leading to delayed interventions and increased mortality.

## Solution

This project implements a blockchain-based parametric insurance system that automatically triggers payouts when climate-based risk indices exceed predefined thresholds. By monitoring temperature, relative humidity, and precipitation data, the system can predict mosquito vector suitability and potential outbreak risks.

## Architecture

The system consists of three interconnected smart contracts:

### 1. Vector Suitability Oracle (`vector-suitability-oracle.clar`)
- Combines temperature, relative humidity (RH), and precipitation data
- Calculates the Aedes mosquito suitability index
- Provides real-time climate data feeds for risk assessment
- Stores historical climate patterns for trend analysis

### 2. Outbreak Proxy Model (`outbreak-proxy-model.clar`)
- Maps suitability anomalies to incidence risk per district
- Analyzes deviations from baseline climate conditions
- Generates risk scores based on environmental factors
- Tracks district-level vulnerability metrics

### 3. Epidemic Payouts (`epidemic-payouts.clar`)
- Manages insurance policy subscriptions
- Monitors risk index thresholds
- Triggers automatic payouts when alert conditions are met
- Distributes funds to policyholders when risk exceeds N consecutive weeks

## Key Features

- **Automated Risk Assessment**: Real-time calculation of dengue outbreak probability based on climate data
- **Transparent Triggers**: Clear, verifiable conditions for payout activation
- **Decentralized Architecture**: No single point of failure or control
- **District-Level Precision**: Localized risk assessment and coverage
- **Historical Data Integration**: Trend analysis for improved predictions
- **Immutable Records**: All transactions and risk assessments stored on-chain

## How It Works

1. **Data Collection**: Climate data (temperature, humidity, precipitation) is recorded for each district
2. **Risk Calculation**: The vector suitability oracle processes climate data to determine mosquito habitat favorability
3. **Outbreak Modeling**: The proxy model converts climate suitability into outbreak risk scores
4. **Threshold Monitoring**: The system tracks when risk indices exceed alert thresholds
5. **Automatic Payout**: When conditions persist for N consecutive weeks, payouts are triggered automatically

## Use Cases

- **Public Health Departments**: Early warning system for resource allocation
- **Healthcare Facilities**: Budget protection against surge demand
- **Community Organizations**: Financial safety net for outbreak response
- **Insurance Providers**: Risk transfer mechanism for dengue outbreaks

## Smart Contract Specifications

### Vector Suitability Oracle
- Accepts climate data inputs from authorized sources
- Calculates normalized suitability scores (0-100)
- Provides query functions for current and historical data

### Outbreak Proxy Model
- Reads suitability scores from the oracle
- Applies epidemiological models to estimate risk
- Maintains district-specific baseline parameters

### Epidemic Payouts
- Manages policy registration and premium collection
- Links policies to specific districts and thresholds
- Executes payouts when trigger conditions are satisfied
- Handles fund management and distribution

## Technical Stack

- **Blockchain**: Stacks (Bitcoin Layer)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet test suite

## Security Considerations

- Input validation for all climate data
- Access control for data providers
- Safe math operations to prevent overflow
- Explicit error handling
- Read-only functions for data queries

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm (for testing)
- Stacks wallet (for deployment)

### Installation
```bash
git clone https://github.com/anasahmadloko-lgtm/Dengue-Climate-Risk-Index.git
cd Dengue-Climate-Risk-Index
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Future Enhancements

- Integration with real-time weather APIs
- Machine learning models for improved predictions
- Multi-region support with cross-district analysis
- Mobile app for policy management
- Historical payout analytics dashboard

## Contributing

Contributions are welcome! Please submit pull requests or open issues for bugs and feature requests.

## License

This project is open source and available under the MIT License.

## Contact

For questions or partnerships, please contact the development team through GitHub issues.

## Acknowledgments

This project aims to contribute to global health security by leveraging blockchain technology for transparent, efficient, and automated public health insurance mechanisms.
