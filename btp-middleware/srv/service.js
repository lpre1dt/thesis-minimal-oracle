const cds = require('@sap/cds')
const chain = require('./lib/chain')

const EXT_SERVICE = 'ZSB_MINIMAL_ORACLE0001'
const GET_PROCESS_STATE_PATH = '/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()'

module.exports = cds.service.impl(async function () {
  const s4 = await cds.connect.to(EXT_SERVICE)

  async function fetchProcessState() {
    const res = await s4.send({ method: 'GET', path: GET_PROCESS_STATE_PATH })
    if (res && typeof res.ProcessState === 'boolean') return res.ProcessState
    throw new Error(`GetProcessState lieferte unerwartete Antwort: ${JSON.stringify(res)}`)
  }

  this.on('getProcessState', async (req) => {
    try {
      return await fetchProcessState()
    } catch (e) {
      // 404 (Service nicht publiziert) ist ein technischer Fehler, NICHT false
      return req.error(502, `GetProcessState in S/4 fehlgeschlagen: ${e.message}`)
    }
  })

  this.on('pushProcessState', async (req) => {
    let processState
    try {
      processState = await fetchProcessState()
    } catch (e) {
      return req.error(502, `GetProcessState in S/4 fehlgeschlagen: ${e.message}`)
    }

    try {
      const txHash = await chain.writeContract('setProcessState', [processState])
      return { processState, txHash }
    } catch (e) {
      return req.error(502, `On-Chain-Write fehlgeschlagen: ${e.message}`)
    }
  })
})
