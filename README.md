
ChargeX is a blockchain-based electric vehicle (EV) charging payment system built on the Stacks blockchain using Clarity smart contracts. The system enables transparent, secure, and automated pay-per-charge transactions for electric vehicle charging stations.

## Features

- **Station Registration**: Register and manage EV charging stations on-chain
- **Pay-per-Charge**: Users pay only for the energy they consume
- **Session Management**: Track charging sessions with start/stop timestamps
- **Dynamic Pricing**: Station owners can set their own rates per kWh
- **Balance Management**: Users maintain wallet balances for seamless payments
- **Revenue Tracking**: Station owners can track earnings and withdraw funds
- **Session History**: Complete audit trail of all charging sessions
- **Energy Consumption Tracking**: Record actual energy delivered per session

## Smart Contract Architecture

The ChargeX system consists of a single smart contract that handles:

- User wallet management (deposits, withdrawals, balance tracking)
- Charging station registry and configuration
- Charging session lifecycle (start, stop, payment settlement)
- Revenue distribution and withdrawal
- Administrative controls and security

## Key Functions

### User Operations
- `deposit-funds`: Add STX to user wallet
- `withdraw-funds`: Withdraw available balance
- `get-user-balance`: Check wallet balance
- `start-charging-session`: Initiate a charging session
- `stop-charging-session`: End session and process payment

### Station Owner Operations
- `register-station`: Register a new charging station
- `update-station-rate`: Modify pricing
- `set-station-active`: Enable/disable station
- `withdraw-station-earnings`: Collect revenue

### Query Functions
- `get-station-info`: Retrieve station details
- `get-session-info`: View session information
- `get-station-earnings`: Check accumulated revenue
- `get-user-session-history`: View charging history

## Data Models

### Charging Station
- Station ID
- Owner principal
- Rate per kWh (in micro-STX)
- Active status
- Location identifier
- Total earnings

### Charging Session
- Session ID
- User principal
- Station ID
- Start time
- End time
- Energy consumed (kWh)
- Total cost
- Status (active/completed)

### User Balance
- Principal address
- Available balance (STX)
- Total sessions completed

## Usage Example

1. **User deposits funds**:
   ```clarity
   (contract-call? .chargex deposit-funds u1000000)
   ```

2. **Station owner registers station**:
   ```clarity
   (contract-call? .chargex register-station u50000 "Station-A-Downtown")
   ```

3. **User starts charging**:
   ```clarity
   (contract-call? .chargex start-charging-session u1)
   ```

4. **User stops charging**:
   ```clarity
   (contract-call? .chargex stop-charging-session u1 u35)
   ```

## Security Features

- Principal-based authentication
- Balance checks before transactions
- Station ownership verification
- Active session validation
- Safe arithmetic operations
- Access control for administrative functions

## Development

### Prerequisites
- Clarinet CLI
- Node.js and npm
- Git

### Setup
```bash
cd chargex
clarinet check
clarinet test
```

### Testing
Run the test suite:
```bash
npm test
```

## Configuration

The project includes configuration files for different networks:
- `settings/Devnet.toml` - Local development
- `settings/Testnet.toml` - Testnet deployment
- `settings/Mainnet.toml` - Production deployment

## License

MIT License

## Contributing

Contributions are welcome! Please follow the standard fork and pull request workflow.

## Future Enhancements

- Multi-token support (different cryptocurrencies)
- Reservation system
- Dynamic pricing based on demand
- Integration with off-chain charging station APIs
- Mobile app integration
- Loyalty rewards program
