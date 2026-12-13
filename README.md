# Zevectra Contracts

Solidity capacity commitment ledger prototype for EVM chains, intended for evaluation on Elysium. This contract tracks operator-declared capacity only. It is NOT escrow, a token, proof of actual liquidity, or a deployed settlement system. No transfer of funds is implemented. Unaudited; do not use for production.

Install Foundry and run forge test. Solidity 0.8.28. Before a testnet deployment independently verify chain ID and RPC, operator identity, and contract behavior. No network addresses or private keys are included.
