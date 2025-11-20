# Alchemy Exchange Protocol

A Clarity smart contract that enables users to pay transaction fees using alternative tokens through an alchemical conversion system. Users can "transmute" supported tokens into STX equivalent for gas payments.

## Overview

The Alchemy Exchange Protocol abstracts gas fee payments by allowing users to pay with various supported tokens instead of STX directly. The contract manages conversion rates, daily limits, and certified transmuters (relayers) who facilitate these transactions.

## Key Concepts

- **Reagents**: Alternative tokens that can be transmuted into transaction fuel (STX)
- **Transmuters**: Certified entities that facilitate transmutation transactions
- **Practitioners**: Users who transmute reagents to pay for gas fees
- **Seals**: Unique transaction identifiers (nonces) that prevent replay attacks
- **Essence Yield**: The STX equivalent value obtained from transmuting reagents
- **Transmutation Levy**: Protocol fee charged on each transmutation (default 0.5%)

## Features

### For Practitioners (Users)
- **Pay gas fees with alternative tokens** instead of STX
- **Automatic conversion** based on current essence ratios (exchange rates)
- **Nonce-based security** prevents transaction replay attacks
- **Expiry timestamps** ensure time-limited transaction validity

### For the Grand Alchemist (Contract Owner)
- **Register new transmutable reagents** with custom conversion rates
- **Update essence ratios** to reflect market conditions
- **Set daily transmutation caps** per reagent for risk management
- **Collect protocol fees** from transmutations
- **Emergency controls** to seal/unseal the laboratory (pause/unpause)

### For Certified Transmuters (Relayers)
- **Facilitate transactions** for users
- **Earn reputation** through successful transmutations
- **Bond STX** to become certified (1 STX minimum)
- **Track mastery scores** based on completed transmutations

## Core Functions

### User Functions

#### `transmute-reagent-to-fuel`
Transmute a reagent (token) into transaction fuel (gas payment).

```clarity
(transmute-reagent-to-fuel 
  (reagent principal)      ;; Token contract address
  (quantity uint)          ;; Amount to transmute
  (seal uint)              ;; Current nonce
  (formula-expiry uint))   ;; Expiration block height
```

**Returns:** `{essence-yield: uint, levy: uint, seal: uint}`

### Admin Functions

#### `register-transmutable-reagent`
Add a new token as a transmutable reagent.

```clarity
(register-transmutable-reagent
  (reagent principal)              ;; Token address
  (essence-ratio uint)             ;; Conversion rate (token per 1 STX)
  (precision-level uint)           ;; Token decimals
  (daily-transmutation-cap uint))  ;; Daily STX limit
```

#### `revise-essence-ratio`
Update the conversion rate for a reagent.

```clarity
(revise-essence-ratio
  (reagent principal)
  (new-ratio uint))
```

#### `seal-laboratory`
Pause/unpause the contract.

```clarity
(seal-laboratory (seal bool))
```

### Transmuter Functions

#### `obtain-transmuter-certification`
Register as a certified transmuter by bonding STX.

```clarity
(obtain-transmuter-certification)
```

#### `facilitate-transmutation`
Process a transmutation on behalf of a practitioner.

```clarity
(facilitate-transmutation
  (practitioner principal)
  (reagent principal)
  (quantity uint)
  (seal uint))
```

## Read-Only Functions

- `get-reagent-properties`: Get information about a specific reagent
- `get-transmuter-credentials`: Get transmuter certification details
- `get-practitioner-seal`: Get current nonce for a user
- `calculate-essence-yield`: Calculate STX equivalent for a token amount
- `calculate-levy`: Calculate protocol fee for a transmutation
- `is-reagent-transmutable`: Check if a token is supported
- `get-reagent-vault-holdings`: Check contract's token reserves

## Security Features

1. **Nonce System (Seals)**: Prevents replay attacks with incrementing nonces
2. **Expiry Timestamps**: Transmutations must be executed before expiration
3. **Daily Limits**: Per-reagent transmutation caps reset every ~144 blocks
4. **Transmuter Bonding**: Relayers must stake STX to become certified
5. **Emergency Pause**: Grand Alchemist can seal the laboratory in emergencies
6. **Rate Validation**: Ensures conversion rates are positive and valid

## Error Codes

- `u100`: Alchemist-only operation
- `u101`: Invalid reagent
- `u102`: Insufficient essence/balance
- `u103`: Invalid quantity
- `u104`: Reagent not transmutable
- `u105`: Transmuter not certified
- `u106`: Seal already used (nonce reuse)
- `u107`: Formula expired
- `u108`: Invalid conversion ratio

## Example Usage Flow

1. **Grand Alchemist** registers a token as transmutable with conversion rate
2. **User** wants to pay gas fees with that token
3. **User** calls `transmute-reagent-to-fuel` with token amount and current nonce
4. **Contract** calculates STX equivalent and protocol fee
5. **Contract** updates reserves, increments nonce, and records transaction
6. **Transmuter** (optional) can facilitate the transaction via `facilitate-transmutation`

## Important Notes

- Conversion rates (essence ratios) must be updated regularly to reflect market conditions
- Daily transmutation caps reset approximately every 144 blocks (~1 day)
- Users must use sequential nonces (seals) for security
- The protocol levy is configurable but capped at 10%
- Transmuters must maintain their bonded stake to remain certified

## Deployment

Initialize with the contract owner as the Grand Alchemist. The initial practitioner seal for the Grand Alchemist is set to 0.
