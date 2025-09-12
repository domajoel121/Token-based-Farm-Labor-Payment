# 🚜 Token-based Farm Labor Payment System
A decentralized payment system for farm workers using weekly token releases on the Stacks blockchain.

## 🌟 Features

- **🏭 Farm Registration**: Register farms with location and owner details
- **👷 Worker Management**: Register workers with hourly rates and farm assignments
- **💰 Secure Payments**: Schedule payments that are locked and released weekly
- **🔐 Access Control**: Farm owners control worker rates and payment schedules
- **📊 Analytics**: Track earnings, hours worked, and payment history
- **⚡ Batch Operations**: Release multiple payments in a single transaction
- **🚨 Emergency Controls**: Contract owner can emergency release payments

## 🛠️ Getting Started

### Prerequisites
- Node.js and npm installed
- Clarinet CLI installed

### Installation
```bash
npm install
clarinet check
```

### Running Tests
```bash
npm test
```

## 📋 Core Functions

### Farm Operations
- `register-farm(name, location)` - Register a new farm
- `fund-farm(farm-id, amount)` - Add tokens to farm balance

### Worker Operations  
- `register-worker(name, farm-id, hourly-rate)` - Register as a worker
- `update-worker-rate(worker, new-rate)` - Update worker's hourly rate

### Payment Operations
- `schedule-payment(worker, hours)` - Schedule locked payment for worker
- `release-payment(payment-id)` - Release payment after 1 week lock period
- `batch-release-payments(payment-ids)` - Release multiple payments at once

## 🔒 Security Features

- **Input Validation**: All inputs are validated for proper format and ranges
- **Access Control**: Role-based permissions for farm owners and workers
- **Time Locks**: Payments are locked for 1 week before release
- **Balance Checks**: Ensures sufficient funds before scheduling payments
- **Emergency Controls**: Contract owner can intervene if needed

## 🎯 UI Suggestions

### 📊 Farm Dashboard
- Real-time farm statistics and worker management
- Payment scheduling interface with hour tracking
- Weekly earnings analytics and export functionality

### 👷 Worker Portal
- Personal earnings dashboard with weekly breakdowns
- Payment history and release countdown timers
- Profile management and farm assignment details

### 💳 Payment Center
- Batch payment release interface for efficiency
- Payment status tracking with visual indicators
- Automated weekly payment notifications

## 🚀 Deployment

The contract uses modern Clarity syntax with `stacks-block-height` and optimized data structures for gas efficiency.

---

