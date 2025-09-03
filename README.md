# 🏆 Leaderboard Smart Contract

A comprehensive Clarity smart contract for managing game leaderboards with immutable score tracking on the Stacks blockchain.

## 🎯 Features

- 👥 **Player Registration**: Register players with unique usernames
- 🎮 **Game Management**: Create and manage multiple games
- 📊 **Score Tracking**: Submit and track scores with immutable records
- 🏅 **Leaderboard Rankings**: Real-time ranking system with automatic updates
- 🔒 **Secure Operations**: Only authorized players can submit scores
- 📈 **Score Validation**: Prevents invalid or negative scores
- ⚡ **Efficient Queries**: Fast retrieval of player stats and rankings

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm

### Installation

1. Clone the repository
```bash
git clone <your-repo-url>
cd leaderboard-smart-contract
```

2. Install dependencies
```bash
npm install
```

3. Run tests
```bash
clarinet test
```

## 📋 Contract Functions

### 🔧 Public Functions

#### Player Management
- `register-player (username)` - Register a new player with username
- `get-player-info (player-id)` - Get player information by ID
- `get-player-by-address (address)` - Get player info by wallet address

#### Game Management
- `create-game (name)` - Create a new game with given name
- `toggle-game-status (game-id)` - Activate/deactivate a game (creator only)
- `get-game-info (game-id)` - Get game information

#### Score Operations
- `submit-score (game-id, score)` - Submit score for a specific game
- `get-player-score (game-id, player-id)` - Get player's score in a game
- `get-player-rank (game-id, player-id)` - Get player's current rank

#### Leaderboard Queries
- `get-leaderboard (game-id, limit)` - Get top players for a game
- `get-top-players (game-id, limit, offset)` - Get paginated leaderboard
- `get-total-players ()` - Get total registered players
- `get-total-games ()` - Get total created games

## 🎮 Usage Examples

### Register a Player
```clarity
(contract-call? .leaderboard-smart-contract register-player "PlayerOne")
```

### Create a Game
```clarity
(contract-call? .leaderboard-smart-contract create-game "Puzzle Game")
```

### Submit a Score
```clarity
(contract-call? .leaderboard-smart-contract submit-score u1 u1500)
```

### Get Leaderboard
```clarity
(contract-call? .leaderboard-smart-contract get-leaderboard u1 u10)
```

### Check Player Rank
```clarity
(contract-call? .leaderboard-smart-contract get-player-rank u1 u1)
```

## 📊 Data Structures

### Players Map
```clarity
{
  address: principal,
  username: string-ascii,
  total-score: uint,
  games-played: uint,
  created-at: uint
}
```

### Games Map
```clarity
{
  name: string-ascii,
  creator: principal,
  active: bool,
  created-at: uint
}
```

### Game Scores Map
```clarity
{
  score: uint,
  submitted-at: uint,
  rank: uint
}
```

## ⚠️ Error Codes

- `u100` - Unauthorized operation
- `u101` - Invalid score (must be positive)
- `u102` - Player not found
- `u103` - Invalid limit parameter
- `u104` - Invalid offset parameter
- `u105` - Game not found

## 🔐 Security Features

- ✅ Only registered players can submit scores
- ✅ Only game creators can toggle game status
- ✅ Score validation prevents negative values
- ✅ Immutable score records with timestamps
- ✅ Protection against duplicate registrations

## 🎯 Key Benefits

- **Transparency**: All scores and rankings are publicly verifiable
- **Immutability**: Score history cannot be altered or deleted
- **Decentralization**: No central authority controls the leaderboard
- **Gas Efficiency**: Optimized for minimal transaction costs
- **Scalability**: Supports multiple concurrent games

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

Run specific tests:
```bash
clarinet test --filter="test-name"
```

## 📜 License

This project is open source and available under the [MIT License](LICENSE).

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

---

*Built with ❤️ using Clarity and Stacks blockchain*
