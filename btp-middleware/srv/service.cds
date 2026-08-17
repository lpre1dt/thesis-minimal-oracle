service OracleService {
  function getProcessState() returns Boolean;

  /// Reads the current process state from S/4 and pushes it on-chain to the
  /// ProcessStateConsumer smart contract (unsigned trusted-oracle write —
  /// the cryptographic attestation over the payload is a later step, once
  /// the actual use case is implemented and SAP itself signs).
  action pushProcessState() returns {
    processState : Boolean;
    txHash        : String;
  };
}
