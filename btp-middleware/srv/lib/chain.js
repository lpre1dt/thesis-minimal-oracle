// override: true is required — @sap/cds's own env loader runs first and
// auto-coerces the 0x-prefixed hex value into a JS Number before this runs.
require('dotenv').config({ override: true })
const { createWalletClient, createPublicClient, http } = require('viem')
const { privateKeyToAccount } = require('viem/accounts')

// Hand-written ABI for the ProcessStateConsumer contract (contracts/src/ProcessStateConsumer.sol)
// — only what the middleware actually calls, analogous to how the external
// SAP service model is hand-written against the RAP contract instead of generated.
const PROCESS_STATE_CONSUMER_ABI = [
  {
    type: 'function',
    name: 'setProcessState',
    inputs: [{ name: '_state', type: 'bool' }],
    outputs: [],
    stateMutability: 'nonpayable',
  },
]

const account = privateKeyToAccount(process.env.ORACLE_PRIVATE_KEY)
const transport = http(process.env.RPC_URL || 'http://127.0.0.1:8545')

const walletClient = createWalletClient({ account, transport })
const publicClient = createPublicClient({ transport })

/**
 * Generic write helper: encodes and submits a transaction against the
 * configured oracle contract, waits for it to be mined, and returns the
 * transaction hash. Basis for future oracle write-functions beyond
 * setProcessState.
 */
async function writeContract(functionName, args) {
  const hash = await walletClient.writeContract({
    address: process.env.ORACLE_CONTRACT,
    abi: PROCESS_STATE_CONSUMER_ABI,
    functionName,
    args,
  })
  await publicClient.waitForTransactionReceipt({ hash })
  return hash
}

module.exports = { writeContract }
