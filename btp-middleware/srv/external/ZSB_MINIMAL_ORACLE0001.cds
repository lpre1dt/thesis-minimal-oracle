/* handgeschrieben nach Contract docs/TECHNISCHER_DURCHSTICH.md Abschnitt 3,
   gegen das publizierte $metadata (X21) verifiziert - cds import nachholbar */
namespace com.sap.gateway.srvd_a2x.zsd_minimal_oracle;

@cds.external : true
service v0001 {
  @cds.external : true
  @cds.persistence.skip : true
  entity OracleState {
    key StateId : String;
  } actions {
    function GetProcessState() returns ZA_MINIMAL_ORACLE_RES;
  };

  type ZA_MINIMAL_ORACLE_RES {
    ProcessState : Boolean;
  }
}
