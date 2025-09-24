# Medical Record Sharing System

## Overview

A secure, patient-controlled medical record sharing system built on the Stacks blockchain. This platform enables patients to maintain control over their medical data while allowing authorized healthcare providers to access critical health information for improved care coordination and treatment outcomes.

## Key Features

### Patient-Controlled Access
- **Data Sovereignty**: Patients maintain complete control over their medical records
- **Granular Permissions**: Selective sharing of specific medical information
- **Access Management**: Real-time permission granting and revocation
- **Consent Tracking**: Immutable record of all data access permissions

### Healthcare Provider Integration
- **Provider Verification**: Authenticated healthcare professional registration
- **Role-Based Access**: Different access levels based on medical specialization
- **Emergency Access**: Critical care protocols for urgent medical situations
- **Audit Compliance**: Complete access logs for regulatory requirements

## Getting Started

### Installation
```bash
# Clone the repository
git clone https://github.com/jv2410620/medical-record-sharing.git
cd medical-record-sharing

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

## Contract Structure

```
contracts/
├── health-record-access.clar      # Main medical record access contract
└── tests/
    └── health-record-access_test.ts
```

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Disclaimer

This system is designed to facilitate secure medical record sharing. Users must ensure compliance with applicable healthcare regulations, privacy laws, and institutional policies.
