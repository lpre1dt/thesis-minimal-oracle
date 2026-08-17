const cds = require('@sap/cds')

const EXT_SERVICE = 'ZSB_MINIMAL_ORACLE0001'
const GET_PROCESS_STATE_PATH = '/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()'

module.exports = cds.service.impl(async function () {
  const s4 = await cds.connect.to(EXT_SERVICE)

  this.on('getProcessState', async (req) => {
    try {
      const res = await s4.send({ method: 'GET', path: GET_PROCESS_STATE_PATH })
      if (res && typeof res.ProcessState === 'boolean') return res.ProcessState
      return req.error(502, `GetProcessState lieferte unerwartete Antwort: ${JSON.stringify(res)}`)
    } catch (e) {
      // 404 (Service nicht publiziert) ist ein technischer Fehler, NICHT false
      return req.error(502, `GetProcessState in S/4 fehlgeschlagen: ${e.message}`)
    }
  })
})
