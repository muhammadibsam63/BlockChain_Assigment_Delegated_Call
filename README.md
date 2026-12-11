# Delegatecall Demo (Solidity + Foundry)

An educational project showing how `delegatecall` works, how it differs from
`call`, where storage layout matters, and how to harden an executor.

> **Status:** Educational code. Not independently audited. Do not deploy with
> real funds.

## What is delegatecall?

`delegatecall` runs another contract's code **in the context of the calling
contract**. The callee's bytecode is executed, but every read and write goes
to the caller's storage. `msg.sender` and `msg.value` are also inherited from
the original call.

```solidity
(bool success, bytes memory returnData) = implementation.delegatecall(data);
```

## How it works internally

1. The caller encodes a function selector and arguments into `data`.
2. The EVM loads `implementation`'s bytecode.
3. That bytecode runs with the caller's storage, balance, `msg.sender`, and
   `msg.value`.
4. Success or failure and the return data come back to the caller.

## call vs delegatecall

| Feature        | call              | delegatecall        |
|----------------|-------------------|---------------------|
| Storage context | Target contract   | Calling contract    |
| msg.sender      | Calling contract  | Original caller     |
| msg.value       | Forwarded value   | Original call value |

## Storage context

Because the caller's storage is used, the logic contract's own state variables
are never modified. In this project `Implementation.number` stays `0` while
`DelegatecallExecutor.number` changes. See `test_ImplementationStorageUnchanged`.

## Storage layout compatibility

Storage is addressed by slot number, not by variable name. The logic contract
and the caller must agree on the order and type of variables. If they do not,
writes land in the wrong slot. `src/StorageCollisionDemo.sol` demonstrates a
case where a logic write overwrites a caller's `owner`.

## Return data and revert handling

- `returnData` holds the raw bytes returned by the callee.
- `DelegatecallExecutor` wraps failures in its own error, carrying the inner
  revert data.
- `SecureDelegatecallExecutor` re-raises the inner revert data unchanged.

## Proxy pattern

A proxy holds state and forwards calls to a logic contract via delegatecall.
Upgrading means pointing the proxy at new logic. This project's
`SecureDelegatecallExecutor` is a minimal version of that idea, without the
full upgrade machinery of production frameworks.

## Security risks

- **Storage layout mismatch**: silent corruption of state, including owner
  fields. See `StorageCollisionDemo.sol`.
- **Unauthorized implementation changes**: anyone who can set the target can
  run arbitrary code against your storage. Mitigated by owner-only setters.
- **Untrusted implementations**: the callee can do anything the caller can.
  Only delegate to code you trust.
- **Function selector collisions**: unrelated functions can share a 4-byte
  selector. Be deliberate about exposed selectors.
- **Reentrancy**: the callee can call back into the caller mid-execution.
  Follow checks-effects-interactions.
- **Upgradeability risks**: a bad upgrade can brick a proxy or corrupt state.

`SecureDelegatecallExecutor` addresses the first two by using hashed admin
slots (so the owner cannot collide with `number`), owner-only configuration,
zero-address checks, code-existence checks, and no caller-chosen target.

## Project layout

```
src/
  Implementation.sol              logic contract
  DelegatecallExecutor.sol        unsafe demo executor
  StorageCollisionDemo.sol        isolated layout-mismatch demo
  SecureDelegatecallExecutor.sol  hardened executor
test/
  DelegatecallTest.t.sol          core delegatecall behavior
  DelegatecallSecurityTest.t.sol  access control, validation, collisions
script/
  Deploy.s.sol                    Anvil and Sepolia deployment
```

## Installation

Requires [Foundry](https://book.getfoundry.sh/getting-started/installation).

```bash
git clone <your-repo-url> delegatecall-demo
cd delegatecall-demo
forge install foundry-rs/forge-std   # skip if lib/forge-std is present
```

## Build and test

```bash
forge fmt
forge build
forge test -vvv
```

## Deployment

Copy the environment template and fill it in:

```bash
cp .env.example .env
source .env
```

**Local Anvil:**

```bash
anvil
forge script script/Deploy.s.sol --rpc-url $ANVIL_RPC_URL --private-key $ANVIL_PRIVATE_KEY --broadcast
```

**Ethereum Sepolia:**

```bash
forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify
```

Use a funded Sepolia test account only. Never commit `.env`.

## Example execution flow

1. Deploy `Implementation` and `DelegatecallExecutor`.
2. Alice calls `exec.setNumber(impl, 42)` with 0 ETH.
3. The executor delegatecalls `Implementation.setNumber(42)`.
4. Slot 0 of the **executor** becomes 42. `impl.number()` remains 0.
5. The event `NumberSet` is emitted with `caller = executor`, because the
   event is emitted from the executor's context.

## Verification status

The contracts and tests were written, but **this project has not yet been
compiled or tested in a Foundry environment**. Run `forge build` and
`forge test -vvv` locally and fix any issues before relying on it.
