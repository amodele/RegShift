# RegShift

RegShift is an on-chain smart contract built on the Stacks blockchain that synthesizes regulatory-environment pivots, policy-change probability, and compliance-cost trajectories. It provides a decentralized, transparent framework for authorized analysts to register regulatory domains, record policy-change signals with probability scores, and track compliance-cost data points over time.

---

## Table of Contents

- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Project Structure](#project-structure)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
  - [Analyst Management](#analyst-management)
  - [Domain Management](#domain-management)
  - [Policy Signal Management](#policy-signal-management)
  - [Compliance Cost Tracking](#compliance-cost-tracking)
  - [Read-Only Functions](#read-only-functions)
- [Error Codes](#error-codes)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

---

## Features

- **Regulatory Domain Registry** -- Create and manage regulatory domains (e.g., fintech, healthcare, energy) with full lifecycle control including activation and deactivation.
- **Policy-Change Signal Tracking** -- Record policy-change signals with granular probability scores (basis points, 0-10000) and impact scores (0-100), enabling precise risk quantification.
- **Compliance-Cost Trajectories** -- Track compliance-cost data points over time with per-domain aggregate summaries, averages, and latest-cost lookups.
- **Weighted Risk Scoring** -- Compute on-chain weighted risk scores for policy signals by combining probability and impact metrics.
- **Role-Based Access Control** -- Owner-managed analyst authorization system that governs who can submit regulatory data.
- **Global Statistics** -- On-chain counters for total domains, signals, and cost entries for off-chain indexing and dashboards.
- **Name-Based Domain Lookup** -- Bidirectional domain lookups by both numeric ID and human-readable name.

---

## Technical Specifications

| Property           | Value                     |
|--------------------|---------------------------|
| Blockchain         | Stacks                    |
| Language           | Clarity (version 3)       |
| Epoch              | Latest                    |
| Contract Name      | RegShift                  |
| Probability Unit   | Basis points (0-10000)    |
| Impact Score Range | 0-100                     |
| ID Scheme          | Auto-incrementing uint    |

---

## Project Structure

```
RegShift/
├── README.md
├── .gitignore
└── RegShift_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── RegShift.clar
    └── settings/
        ├── Devnet.toml
        ├── Mainnet.toml
        └── Testnet.toml
```

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later recommended)
- [Stacks CLI](https://docs.stacks.co/) (for mainnet/testnet deployment)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/<your-org>/RegShift.git
cd RegShift/RegShift_contract
```

2. Verify the project compiles:

```bash
clarinet check
```

3. Launch a local development console:

```bash
clarinet console
```

4. Run contract tests (if available):

```bash
clarinet test
```

---

## Usage Examples

All examples below assume you are running in a `clarinet console` session. The deployer address is used as the contract owner.

### Register an Analyst

Only the contract owner can register analysts:

```clarity
(contract-call? .RegShift register-analyst 'ST1ANALYST... "alice")
;; Returns: (ok true)
```

### Create a Regulatory Domain

Analysts and the contract owner can create domains:

```clarity
(contract-call? .RegShift create-domain "fintech" "Financial technology regulatory environment")
;; Returns: (ok u1)
```

### Record a Policy-Change Signal

Submit a new policy signal with a probability of 75.50% (7550 basis points) and an impact score of 80:

```clarity
(contract-call? .RegShift record-policy-signal u1 "Basel IV Implementation" "New capital requirements expected in Q3" u7550 u80)
;; Returns: (ok u1)
```

### Update Signal Probability

Revise the probability estimate for an existing signal:

```clarity
(contract-call? .RegShift update-signal-probability u1 u8200)
;; Returns: (ok true)
```

### Record a Compliance-Cost Entry

Log a compliance cost data point for a domain:

```clarity
(contract-call? .RegShift record-cost-entry u1 "2026-Q1" u500000 "USD")
;; Returns: (ok u1)
```

### Query Data

```clarity
;; Get domain details
(contract-call? .RegShift get-domain u1)

;; Look up a domain by name
(contract-call? .RegShift get-domain-id-by-name "fintech")

;; Get a policy signal
(contract-call? .RegShift get-policy-signal u1)

;; Get the weighted risk score for a signal
(contract-call? .RegShift get-signal-risk-score u1)

;; Get domain cost summary and average
(contract-call? .RegShift get-domain-cost-summary u1)
(contract-call? .RegShift get-domain-average-cost u1)

;; Get global statistics
(contract-call? .RegShift get-global-stats)
```

---

## Contract Functions

### Analyst Management

| Function | Access | Parameters | Returns | Description |
|---|---|---|---|---|
| `register-analyst` | Owner | `analyst-address: principal`, `name: string-ascii 64` | `(ok true)` | Register a new authorized analyst. |
| `deactivate-analyst` | Owner | `analyst-address: principal` | `(ok true)` | Deactivate an existing analyst, revoking submission rights. |
| `reactivate-analyst` | Owner | `analyst-address: principal` | `(ok true)` | Reactivate a previously deactivated analyst. |

### Domain Management

| Function | Access | Parameters | Returns | Description |
|---|---|---|---|---|
| `create-domain` | Owner / Analyst | `name: string-ascii 64`, `description: string-ascii 256` | `(ok uint)` | Create a new regulatory domain. Returns the domain ID. |
| `deactivate-domain` | Owner | `domain-id: uint` | `(ok true)` | Deactivate a regulatory domain, preventing new signals and cost entries. |

### Policy Signal Management

| Function | Access | Parameters | Returns | Description |
|---|---|---|---|---|
| `record-policy-signal` | Owner / Analyst | `domain-id: uint`, `title: string-ascii 128`, `description: string-ascii 256`, `probability-bps: uint`, `impact-score: uint` | `(ok uint)` | Record a new policy-change signal. Probability in basis points (0-10000). Impact score 0-100. Returns signal ID. |
| `update-signal-probability` | Owner / Analyst | `signal-id: uint`, `new-probability-bps: uint` | `(ok true)` | Update the probability score of an existing signal. |
| `update-signal-impact` | Owner / Analyst | `signal-id: uint`, `new-impact-score: uint` | `(ok true)` | Update the impact score of an existing signal. |

### Compliance Cost Tracking

| Function | Access | Parameters | Returns | Description |
|---|---|---|---|---|
| `record-cost-entry` | Owner / Analyst | `domain-id: uint`, `period-label: string-ascii 32`, `cost-amount: uint`, `currency-code: string-ascii 8` | `(ok uint)` | Record a compliance-cost data point. Automatically updates the domain cost summary. Returns entry ID. |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-analyst` | `analyst-address: principal` | `optional {name, registered-at, active}` | Retrieve analyst details. |
| `is-active-analyst` | `analyst-address: principal` | `bool` | Check whether an address is an active analyst. |
| `get-domain` | `domain-id: uint` | `optional {name, description, creator, created-at, active, signal-count, cost-entry-count}` | Retrieve full domain record. |
| `get-domain-id-by-name` | `name: string-ascii 64` | `optional uint` | Look up a domain ID by its name. |
| `get-policy-signal` | `signal-id: uint` | `optional {domain-id, title, description, probability-bps, impact-score, analyst, created-at, updated-at}` | Retrieve a policy signal record. |
| `get-cost-entry` | `entry-id: uint` | `optional {domain-id, period-label, cost-amount, currency-code, analyst, recorded-at}` | Retrieve a cost entry record. |
| `get-domain-cost-summary` | `domain-id: uint` | `optional {total-cost, entry-count, latest-cost, latest-period}` | Retrieve aggregate cost data for a domain. |
| `get-domain-average-cost` | `domain-id: uint` | `(ok uint)` or error | Compute the average compliance cost for a domain (total-cost / entry-count). |
| `get-global-stats` | none | `{total-domains, total-signals, total-cost-entries}` | Retrieve global counters for all tracked entities. |
| `get-next-ids` | none | `{next-domain-id, next-signal-id, next-cost-entry-id}` | Retrieve the next auto-increment IDs. Useful for off-chain indexing. |
| `get-signal-risk-score` | `signal-id: uint` | `(ok uint)` or error | Compute a weighted risk score: `(probability-bps * impact-score) / 100`. |

---

## Error Codes

| Code | Constant | Description |
|------|---|---|
| `u1000` | `ERR-NOT-AUTHORIZED` | Caller is not the contract owner or an active analyst. |
| `u1001` | `ERR-DOMAIN-EXISTS` | A domain with the given name already exists. |
| `u1002` | `ERR-DOMAIN-NOT-FOUND` | The specified domain ID does not exist. |
| `u1003` | `ERR-INVALID-PROBABILITY` | Probability value exceeds 10000 basis points. |
| `u1004` | `ERR-INVALID-COST` | Cost amount must be greater than zero. |
| `u1005` | `ERR-SIGNAL-NOT-FOUND` | The specified signal ID does not exist. |
| `u1006` | `ERR-ANALYST-EXISTS` | The analyst address is already registered. |
| `u1007` | `ERR-ANALYST-NOT-FOUND` | The analyst address is not registered. |
| `u1008` | `ERR-DOMAIN-INACTIVE` | The target domain has been deactivated. |
| `u1009` | `ERR-INVALID-INPUT` | A required string field is empty or a score is out of range. |

---

## Deployment Guide

### Devnet (Local)

1. Start a local Devnet environment:

```bash
cd RegShift_contract
clarinet devnet start
```

2. The contract will be automatically deployed according to the settings in `settings/Devnet.toml`.

### Testnet

1. Configure your deployer wallet in `settings/Testnet.toml`.

2. Ensure you have testnet STX tokens. You can obtain them from the [Stacks Testnet Faucet](https://explorer.hiro.so/sandbox/faucet?chain=testnet).

3. Deploy using Clarinet:

```bash
clarinet deployments apply --testnet
```

4. Verify the deployment on the [Stacks Explorer](https://explorer.hiro.so/?chain=testnet).

### Mainnet

1. Configure your deployer wallet in `settings/Mainnet.toml`.

2. Ensure the deployer account holds sufficient STX for transaction fees.

3. Deploy:

```bash
clarinet deployments apply --mainnet
```

4. After deployment, the deploying address becomes the permanent `CONTRACT-OWNER` with exclusive administrative privileges. Choose this address carefully.

---

## Security Notes

- **Immutable Owner**: The `CONTRACT-OWNER` is set to `tx-sender` at deployment time and cannot be transferred. The deploying address permanently holds all administrative privileges.
- **Role-Based Access**: Only the contract owner can register, deactivate, or reactivate analysts. Data submission (domains, signals, cost entries) is restricted to the owner and active analysts.
- **Input Validation**: All public functions validate inputs including non-empty strings, probability bounds (0-10000 bps), impact score bounds (0-100), and positive cost amounts.
- **Domain Lifecycle**: Deactivated domains cannot receive new policy signals or cost entries. This prevents data submission to deprecated regulatory categories.
- **No Token Transfers**: This contract does not handle STX or fungible/non-fungible token transfers, which limits the surface area for financial exploits.
- **Integer Arithmetic**: The `get-domain-average-cost` and `get-signal-risk-score` functions use integer division, which truncates fractional results. Off-chain consumers should account for this when interpreting values.
- **Data Immutability**: Once recorded, cost entries and signal metadata (title, description, domain assignment) cannot be modified. Only probability and impact scores on signals can be updated.
- **No Re-entrancy Risk**: Clarity's design prevents re-entrancy attacks by disallowing recursive contract calls within a single transaction.

---

## License

This project is provided as-is. See the repository for license details.
