# SoilSense - Decentralized Agricultural Soil Monitoring Network

A Clarity smart contract for the Stacks blockchain that enables decentralized soil health tracking through a network of staked sensors monitoring nutrient levels, moisture, and pH balance across farmlands.

## Overview

SoilSense creates a trustless network where sensors stake STX tokens to report soil health data. The system validates submissions, aggregates readings from multiple sensors, and maintains data quality through economic incentives and validation rules.

## Key Features

### Sensor Network
- **Staked Participation**: Sensors must stake a minimum of 1 STX to join the network
- **Reputation Tracking**: Each sensor has a trustworthiness score based on report history
- **Activity Monitoring**: Tracks total reports and last activity for each sensor

### Data Validation
- **Farmland Whitelisting**: Optional registration system for authorized farmlands
- **Input Validation**: Comprehensive checks for data values, accuracy, and farmland codes
- **Deviation Limits**: Prevents extreme data variations (max 20% deviation from previous readings)
- **Freshness Checks**: Data older than ~24 hours (144 blocks) is flagged as obsolete

### Data Aggregation
- **Multi-Source Analytics**: Tracks median, average, min, and max values
- **Trust Scoring**: Aggregated data includes trust scores based on sensor reputation
- **Submission Tracking**: Records individual sensor submissions for verification

## Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MIN-SENSOR-STAKE` | 1,000,000 µSTX | Minimum stake required (1 STX) |
| `MAX-DATA-AGE` | 144 blocks | ~24 hours data validity |
| `MAX-DEVIATION` | 2000 basis points | 20% maximum deviation |
| `MAX-ACCURACY` | 18 | Maximum accuracy digits |

## Error Codes

- `u400` - Permission denied
- `u401` - Sensor already registered
- `u402` - Sensor not found or unavailable
- `u403` - Data corrupted or invalid
- `u404` - Data too old (obsolete)
- `u405` - Insufficient stake amount
- `u406` - Sensor is disabled
- `u407` - Data deviation too high
- `u408` - Unknown farmland
- `u409` - Invalid accuracy parameter

## Core Functions

### Sensor Management

#### `register-sensor()`
Register as a soil sensor by staking STX tokens.

**Requirements:**
- Network must be enabled
- Sensor not already registered
- Minimum 1 STX balance for stake

**Returns:** `(ok true)` on success

**Example:**
```clarity
(contract-call? .soilsense register-sensor)
```

#### `unregister-sensor()`
Unregister from the network and retrieve staked tokens.

**Requirements:**
- Sensor must be registered and enabled
- Network must be enabled

**Returns:** `(ok true)` and returns staked STX

### Data Submission

#### `submit-data(farmland, data-value, accuracy)`
Submit soil health data for a specific farmland.

**Parameters:**
- `farmland` (string-ascii 32): Farmland identifier code
- `data-value` (uint): Soil measurement value
- `accuracy` (uint): Measurement precision (0-18 decimal places)

**Validation:**
- Farmland must be registered (if whitelist enabled)
- Data value must be positive and within bounds
- Accuracy must be 0-18
- Deviation from previous reading must be ≤20%
- Sensor must be active and enabled

**Returns:** `(ok true)` on successful submission

**Example:**
```clarity
(contract-call? .soilsense submit-data "FARM-001" u7500 u2)
```

### Read-Only Functions

#### `get-sensor-info(sensor)`
Retrieve information about a specific sensor.

**Returns:**
```clarity
{
    is-enabled: bool,
    stake-amount: uint,
    trustworthiness: uint,
    total-reports: uint,
    last-activity-height: uint
}
```

#### `get-soil-data(farmland)`
Get the latest soil data for a farmland.

**Returns:**
```clarity
{
    data-value: uint,
    accuracy: uint,
    last-checked: uint,
    check-count: uint,
    sensor: principal
}
```

#### `get-aggregated-analytics(farmland)`
Retrieve aggregated analytics from multiple sensors.

**Returns:**
```clarity
{
    median-value: uint,
    average-value: uint,
    min-value: uint,
    max-value: uint,
    accuracy: uint,
    last-aggregate: uint,
    data-sources: uint,
    trust-score: uint
}
```

#### `get-latest-analytics(farmland)`
Get the most recent analytics with freshness validation.

**Returns:** `(ok data)` if fresh, `(err u404)` if obsolete

#### `is-valid-sensor(sensor)`
Check if a sensor is enabled and properly staked.

**Returns:** `true` or `false`

### Administrative Functions

#### `add-registered-farmland(farmland)`
Add a farmland to the whitelist (admin only).

**Access:** Farm administrator only

#### `remove-registered-farmland(farmland)`
Remove a farmland from the whitelist (admin only).

**Access:** Farm administrator only

## Data Structures

### Soil Sensors Map
Tracks all registered sensors and their metrics:
- Enabled status
- Stake amount
- Trustworthiness score (0-100)
- Total reports submitted
- Last activity block height

### Soil Data Map
Stores current soil readings per farmland:
- Latest measurement value
- Accuracy level
- Last check timestamp
- Total check count
- Reporting sensor

### Aggregated Analytics Map
Maintains statistical analysis per farmland:
- Median, average, min, max values
- Combined accuracy
- Last aggregation timestamp
- Number of contributing sensors
- Overall trust score

## Usage Example

### Setting Up as a Sensor

```clarity
;; 1. Register as a sensor (requires 1 STX)
(contract-call? .soilsense register-sensor)

;; 2. Submit soil data
(contract-call? .soilsense submit-data "FARM-001" u6800 u2)

;; 3. Check your sensor info
(contract-call? .soilsense get-sensor-info tx-sender)
```

### Reading Data

```clarity
;; Get latest soil data for a farmland
(contract-call? .soilsense get-soil-data "FARM-001")

;; Get aggregated analytics (if multiple sensors reported)
(contract-call? .soilsense get-aggregated-analytics "FARM-001")

;; Get latest with freshness check
(contract-call? .soilsense get-latest-analytics "FARM-001")
```

## Security Considerations

### Economic Security
- Staking requirements create economic accountability
- Malicious sensors risk losing their stake
- Trustworthiness scoring incentivizes accurate reporting

### Data Integrity
- Deviation limits prevent extreme outliers
- Multiple validation checks on all inputs
- Freshness requirements ensure data relevance

### Access Control
- Administrative functions restricted to farm administrator
- Network can be disabled in emergencies
- Sensor registration controlled through staking

## Development Status

This contract provides core functionality for decentralized soil monitoring. Future enhancements could include:
- Slashing mechanisms for inaccurate data
- Reward distribution for reliable sensors
- Enhanced aggregation algorithms
- Cross-farmland analytics
- Integration with IoT sensor devices

## License

This smart contract is provided as-is for agricultural monitoring applications.

## Contributing

Contributions are welcome. Please ensure all changes maintain backward compatibility and include appropriate validation checks.