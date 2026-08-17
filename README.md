# Technischer Durchstich — Single Source of Truth

> **Status:** Durchstich vollständig **umgesetzt und verifiziert**
> (RAP-Service, CAP-Middleware, Smart Contract — End-to-End-Test erfolgreich,
> Stand 2026-08-15). Offen: Finalisierung des Thesis-Abschnitts.
>
> Dieses Dokument ist die **einzige verbindliche Referenz** für alle Agents, die am
> technischen Durchstich der Masterarbeit arbeiten (RAP-Service, CAP-Middleware,
> Smart Contract). Es dokumentiert die Architektur und insbesondere die
> **Schnittstelle des SAP-seitigen RAP-Service**, gegen den die CAP-Middleware
> parallel entwickelt wird.
>
> **Änderungsprotokoll:** Wer bei der Umsetzung von diesem Dokument abweicht,
> dokumentiert die Abweichung **umgehend** im Abschnitt
> [Änderungs-Log](#änderungs-log) — inklusive Datum, Objekt und Grund.
> Diese Regel hat Vorrang vor Geschwindigkeit.
>
> Fachliche Grundlage: Masterarbeit Lukas Preidt, Kapitel 4
> (`chapters/04_praktische_evaluation.tex`, Abschnitt „Technischer Durchstich").
> Die Finalisierung des Thesis-Abschnitts auf Basis dieses Dokuments erfolgt
> gesondert am Ende der Umsetzung.

---

## 1. Zielbild

Nachweis, dass ein Prozesszustand aus einem SAP-S/4HANA-System von einem
Smart Contract abgefragt werden kann. Stand 2026 bietet SAP S/4HANA keine
native Möglichkeit, Oracles zu exponieren — daher drei Komponenten:

```
┌─────────────────────┐   OData V4 (Web API)   ┌──────────────────────┐   Oracle-Aufruf   ┌─────────────────────┐
│  SAP S/4HANA (X21)  │ ◄────────────────────  │  CAP-Middleware      │ ◄──────────────── │  Smart Contract     │
│  RAP-Service        │ ─────────────────────► │  (lokal, Node.js)    │ ────────────────► │  (Solidity, lokal)  │
│  ZSB_MINIMAL_ORACLE │   { ProcessState: T/F }│  implementiert Oracle│   Prozesszustand  │  fragt Zustand ab   │
└─────────────────────┘                        └──────────────────────┘                   └─────────────────────┘
```

| Komponente | Technologie | Laufzeitort | Verantwortung |
| --- | --- | --- | --- |
| RAP-Service | ABAP RESTful Programming Model, OData V4 | SAP-System X21 | Liefert Prozesszustand (true/false) per RAP Function |
| Middleware | Cloud Application Programming Model (CAP) | lokal | Ruft RAP-Service ab, implementiert Oracle, leitet Zustand an Smart Contract weiter |
| Smart Contract | Solidity | lokal (Test-Chain) | Fragt Zustand bei der Middleware (Oracle) ab und reagiert darauf |

**Scope dieses Dokuments SAP-seitig:** nur der RAP-Service. Middleware und
Smart Contract werden separat (durch andere Agents) implementiert; für sie ist
Abschnitt [3. Schnittstellen-Contract](#3-schnittstellen-contract-rap-service)
verbindlich.

---

## 2. RAP-Service: Objektinventar (SAP X21)

- **System:** X21 (on-prem, ABAP Release 758), Mandant gemäß Anmeldung
- **Package:** `$TMP` (lokal, **kein Transport**, keine Transportaufzeichnung)
- **Namenspräfix:** `Z_MINIMAL_ORACLE` (vom Architekten vorgegeben)
- **Expositionsart:** OData V4, Binding-Kategorie **Web API** (nicht UI)
- **Fachliche Semantik (Durchstich):** Die Function liefert einen fest
  verdrahteten Zustand `ProcessState = true`. Es findet **keine** echte
  Belegprüfung (VBAK/LIKP o. ä.) statt — der Durchstich beweist nur die
  technische Abrufbarkeit.

| # | Objektname | Typ | Zweck |
| --- | --- | --- | --- |
| 1 | `Z_MINIMAL_ORACLE` | DDLS Custom Entity | Technische Träger-Entität (RAP kann Functions nur an ein BO binden). Enthält **nur** den Schlüssel `StateId`, **keine** Zustandsfelder. |
| 2 | `ZCL_MINIMAL_ORACLE_Q` | CLAS | Query-Provider (`IF_RAP_QUERY_PROVIDER`), Pflicht für Custom Entities; liefert genau eine Dummy-Zeile. |
| 3 | `ZA_MINIMAL_ORACLE_RES` | DDLS Abstract Entity | Resultatstruktur der Function: `ProcessState : abap_boolean`. |
| 4 | `Z_MINIMAL_ORACLE` | BDEF (unmanaged) | `define behavior for Z_MINIMAL_ORACLE alias OracleState`; `lock master`; `authorization master ( global )`; `field ( readonly ) StateId`; `static function GetProcessState result [1] ZA_MINIMAL_ORACLE_RES;` |
| 5 | `ZBP_MINIMAL_ORACLE` | CLAS (Behavior Pool) | Lokale Klasse `lhc_OracleState`: `GetProcessState FOR READ IMPORTING keys FOR FUNCTION OracleState~GetProcessState RESULT result` → füllt `%param-ProcessState = abap_true`. |
| 6 | `ZSD_MINIMAL_ORACLE` | SRVD | `expose Z_MINIMAL_ORACLE as OracleState;` (Alias `OracleState` → externer Entity-Set-Name) |
| 7 | `ZSB_MINIMAL_ORACLE` | SRVB | OData V4, Kategorie **Web API**, Version `0001`; **publiziert** (2026-08-10). |

**Bewusste Design-Entscheidungen (nicht abweichen ohne Log-Eintrag):**

1. Der Zustand wird **ausschließlich** über die RAP Function geliefert — die
   Entität selbst trägt keinen Zustand (Vorgabe aus der Thesis und vom
   Architekten bestätigt).
2. `static function` (set-gebunden): kein Instanz-Key beim Aufruf nötig.
3. Kein Draft, keine Persistenz, keine echten Authorization Checks. `strict(2)` erfordert allerdings die Pflicht-Clauses `lock master` (plain, nicht `unmanaged`) und `authorization master ( global )` — technische Pflicht, keine fachlichen Prüfungen. `@AccessControl.authorizationCheck` ist bei Custom Entities nicht zulässig und wurde entfernt.
4. Bestehender Alt-Stand im Package `$Z_THESIS_ORACLE` bleibt unverändert und
   ist **nicht** Teil dieses Durchstichs.

---

## 3. Schnittstellen-Contract (RAP-Service)

> Verbindlich für die CAP-Middleware. URL-Pfad folgt dem SAP-Standardmuster
> für OData-V4-Web-APIs; **finale URL verifiziert** (siehe Änderungs-Log).

### 3.1 Basis-URL

```
https://itsapl0411.mymhp.net:44300/sap/opu/odata4/sap/zsb_minimal_oracle/srvd_a2x/sap/zsd_minimal_oracle/0001/
```

| Element | Wert |
| --- | --- |
| Protokoll | HTTPS, OData V4 (JSON) |
| Authentifizierung | Basic Auth (SAP-Benutzer/Passwort des X21-Systems) |
| CSRF | nicht erforderlich (nur lesende GET-Zugriffe) |
| Metadata | `GET {Basis-URL}/$metadata` |

### 3.2 Entity Set (Träger-Entität)

```
GET {Basis-URL}/OracleState
```

Antwort: genau ein Eintrag `{ "StateId": "STATE" }` — technisch notwendige
Hülle, fachlich **ohne** Bedeutung. Die Middleware benötigt diesen Aufruf
nicht zwingend; maßgeblich ist 3.3.

> **Hinweis (2026-08-10):** Der Aufruf liefert derzeit HTTP 501, da der
> Query-Provider kein Paging implementiert. Für den Durchstich irrelevant —
> die Oracle-Schnittstelle ist ausschließlich 3.3. Siehe Änderungs-Log.

### 3.3 Function Import — der eigentliche Oracle-Zugriff

> **Korrektur (2026-08-10):** SAP OData V4 akzeptiert bound Operations nur
> namespace-qualifiziert. Die tatsächlich aufgerufene URL ist daher
> `GET {Basis-URL}/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()`
> — siehe Änderungs-Log.

```
GET {Basis-URL}/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()
```

| Eigenschaft | Wert |
| --- | --- |
| Binding | statisch, an Entity-Set `OracleState` gebunden |
| HTTP-Methode | GET |
| Eingabeparameter | keine |
| Erfolg | HTTP 200 |

**Response (verifiziert 2026-08-10):**

```json
{
  "@odata.context": "../$metadata#com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.ZA_MINIMAL_ORACLE_RES",
  "ProcessState": true
}
```

| Feld | Typ | Bedeutung |
| --- | --- | --- |
| `ProcessState` | Boolean (Edm.Boolean) | Prozesszustand. Im Durchstich fest `true`. `false` bzw. kein Wert = Zustand nicht eingetreten. |

### 3.4 Fehlerverhalten

| Fall | Verhalten |
| --- | --- |
| Service nicht erreichbar / nicht publiziert | HTTP 404 — Middleware muss das als technischen Fehler behandeln, **nicht** als `false` |
| Function liefert `ProcessState = false` | Fachlicher Zustand „nicht eingetreten" |
| Authentifizierung fehlgeschlagen | HTTP 401/403 |

---

## 4. CAP-Middleware (separater Agent)

- Implementiert das Oracle: ruft periodisch bzw. auf Anfrage des Smart
  Contract den Function Import (3.3) auf und reicht `ProcessState` an den
  Smart Contract weiter.
- Konsumiert **ausschließlich** den in Abschnitt 3 dokumentierten Contract.
- Läuft lokal (Node.js), Anbindung an X21 per OData V4 + Basic Auth.
- Details der Middleware-Implementierung (Framework-Code, Polling-Intervall,
  Chain-Anbindung) sind **nicht** Gegenstand dieses Dokuments, wohl aber ihre
  Konsumentensicht auf Abschnitt 3.

**Umsetzung (Stand 2026-08-10):** Repository
`/Users/lpreidt/thesis-minimal-middleware` (CAP, Node.js). Der Smart Contract
ruft die Middleware per
`GET http://localhost:4004/odata/v4/oracle/getProcessState()` auf (CAP-Function,
on-demand, kein Polling); Antwort `{ "value": true }` bzw. `false`. Die Middleware
ruft den S/4-Function-Import über `cds.connect.to('ZSB_MINIMAL_ORACLE0001')`
(HTTP-GET auf `{Basis-URL}/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()`,
Basic Auth, Credentials in lokaler `.env`, nicht versioniert). Fehler-Mapping:
HTTP 404/Netzwerkfehler → HTTP 502 an den Consumer (technischer Fehler,
**nicht** `false`); `ProcessState = false` → `{ "value": false }`.
Das externe Modell (`srv/external/ZSB_MINIMAL_ORACLE0001.cds`) ist handgeschrieben
nach Abschnitt 3; ein `cds import` vom publizierten Service ist nachträglich
möglich. **End-to-End verifiziert:** `GET getProcessState()` liefert
`{ "value": true }` (HTTP 200) über X21.

## 5. Smart Contract (separater Agent)

- Solidity, lokale Test-Chain.
- Fragt den Prozesszustand bei der Middleware (Oracle) ab und reagiert
  entsprechend (Zustandsübergang / Zahlungsauslösung o. ä.).
- Kommuniziert nie direkt mit SAP — immer über die Middleware.

> **Anmerkung (2026-08-15):** Ein Solidity-Contract kann keine ausgehenden
> HTTP-Aufrufe tätigen, „fragt ... ab" ist daher nicht wörtlich zu nehmen.
> Realisiert ist das Gegenteil: die Middleware **pusht** den Zustand aktiv
> per On-Chain-Transaktion an den Contract (Details unten und im
> Änderungs-Log).

**Umsetzung (Stand 2026-08-15):** Repository
`/Users/lpreidt/thesis-minimal-middleware/contracts` (Foundry). Die
CAP-Middleware besitzt einen eigenen Chain-Client
(`srv/lib/chain.js`, `viem`) und ist damit selbst der aktive Absender der
On-Chain-Transaktion — kein separates Relay-Skript nötig. Neue Action
`POST http://localhost:4004/odata/v4/oracle/pushProcessState` (Action statt
Function, da Seiteneffekt): liest den Zustand über dieselbe
`fetchProcessState()`-Logik wie `getProcessState()` (Abschnitt 4) und schickt
ihn per Transaktion an den Contract; Rückgabe `{ processState, txHash }`.
Fehler beim Chain-Write (z. B. Anvil nicht erreichbar) → HTTP 502, analog zum
S/4-Fehler-Mapping.

Contract `ProcessStateConsumer.sol`:

```solidity
contract ProcessStateConsumer {
    address public immutable oracle;
    bool    public processState;
    uint256 public lastUpdated;

    event ProcessStateUpdated(bool processState, uint256 timestamp);

    constructor(address _oracle) { oracle = _oracle; }

    function setProcessState(bool _state) external {
        require(msg.sender == oracle, "not authorized oracle");
        processState = _state;
        lastUpdated = block.timestamp;
        emit ProcessStateUpdated(_state, block.timestamp);
    }
}
```

**Bewusste Design-Entscheidungen (nicht abweichen ohne Log-Eintrag):**

1. **Kein kryptografischer Signatur-Layer über die Nutzdaten.** Der Contract
   vertraut ausschließlich der aufrufenden Adresse (`msg.sender == oracle`,
   im Deploy-Script gesetzt) — kein EIP-712, keine Nonce/Deadline. Grund:
   bewusste Scope-Entscheidung des Autors — für den technischen Durchstich
   reicht der Nachweis, dass der Zustand überhaupt beim Contract ankommt. Die
   kryptografische Attestierung kommt erst mit der Implementierung des
   eigentlichen Use Case, und dann signiert **SAP selbst**, nicht die
   Middleware (siehe Änderungs-Log).
2. Die Ethereum-Transaktion selbst ist zwangsläufig mit einem Private Key
   signiert (`ORACLE_PRIVATE_KEY` in der `.env` der Middleware, lokaler
   Anvil-Test-Key) — das ist die technisch unvermeidliche
   Transaktionssignatur jeder Wallet, nicht die oben genannte, bewusst
   ausgelassene Attestierung über die Nutzdaten selbst.
3. Keine Business-Logik (Escrow, Zahlungsauslösung) im Contract — der
   Durchstich ist use-case-unabhängig (vgl. Kapitel 4 der These); der
   Contract setzt nur `processState`/`lastUpdated` und emittiert ein Event.
4. `contracts/` liegt im selben Git-Repo wie `srv/` (Repo wurde für diesen
   Schritt initialisiert), da Foundry für `forge-std` ein Git-Repo braucht.

**End-to-end verifiziert (2026-08-15):** Lokale Anvil-Chain (`chainId 31337`),
Contract deployt auf `0x5FbDB2315678afecb367f032d93F642f64180aa3` (Oracle =
Anvil-Account `0x70997970C51812dc3A010C7d01b50e0d17dc79C8`). Aufruf `POST
.../pushProcessState` lieferte `{ "processState": true, "txHash":
"0xfc51907d069cb1e2f6c4da85e61dd83d364c67d34622303675ff355cd1c4c7bf" }`
(HTTP 200); `cast call ... processState()(bool)` bestätigt `true` on-chain.
Negativtest bestätigt: Aufruf von `setProcessState` durch eine andere
Adresse revertiert mit `"not authorized oracle"`. `forge test` (3 Tests) grün.

---

## 6. Umsetzungsstatus

| Schritt | Status |
| --- | --- |
| Architektur & Schnittstelle definiert | ✅ (dieses Dokument) |
| Objekte 1–7 in X21 angelegt & aktiviert | ✅ |
| Service Binding publiziert, finale URL bestätigt | ✅ `https://itsapl0411.mymhp.net:44300/sap/opu/odata4/sap/zsb_minimal_oracle/srvd_a2x/sap/zsd_minimal_oracle/0001/` |
| HTTP-Verifikation (`GetProcessState` → `true`) | ✅ direkt gegen X21 (HTTP 200, `ProcessState: true`) |
| CAP-Middleware | ✅ (`/Users/lpreidt/thesis-minimal-middleware`, `GET /odata/v4/oracle/getProcessState()` → `{ "value": true }`, siehe Abschnitt 4) |
| Smart Contract | ✅ (`/Users/lpreidt/thesis-minimal-middleware/contracts`, `ProcessStateConsumer.setProcessState()`, siehe Abschnitt 5) |
| Thesis-Abschnitt 4 finalisiert | ⬜ am Ende, auf Basis dieses Dokuments |

---

## 7. Änderungs-Log

> Jede Abweichung von diesem Dokument wird hier **sofort** festgehalten:
> Datum, betroffenes Objekt/Schnittstelle, Abweichung, Grund.

| Datum | Objekt | Abweichung | Grund |
| --- | --- | --- | --- |
| 2026-08-10 | §2 Obj. 4/5 (BDEF/BP) | BDEF bekommt zusätzlich `alias OracleState`; Handler-Methode wird `GetProcessState FOR READ IMPORTING keys FOR FUNCTION OracleState~GetProcessState RESULT result` | Statische Functions werden im Behavior Pool als `FOR READ ... FOR FUNCTION`-Handler implementiert (nicht `FOR BEHAVIOR`); Alias erforderlich, damit der Handler auf die Entität referenzieren kann |
| 2026-08-10 | §2 Obj. 1 (DDLS) | Träger-Entität als `define root custom entity` (nicht plain custom entity) | BDEF erfordert Wurzelentität, die für Behavior-Implementierung freigegeben ist |
| 2026-08-10 | §2 Obj. 4 (BDEF) | `lock master` (plain) statt `lock master unmanaged`; `authorization master ( global )` statt `( none )` | `strict(2)`-Pflicht-Clauses; `unmanaged`-Lock nur bei managed BO, `( none )` auf Release ungültig |
| 2026-08-10 | `.abaplint.json` | Lint-Regel `check_abstract` für `^zbp_`-Klassen deaktiviert (exclude) | Behavior-Pool-Klassen sind per SAP-Muster `ABSTRACT FINAL` — Regel-Warnung war ein Fehlalarm |
| 2026-08-10 | §3.1 Basis-URL | Host/Port konkretisiert (`itsapl0411.mymhp.net:44300`) statt Platzhalter | Service publiziert und URL verifiziert |
| 2026-08-10 | §3.3 Function Import | URL wird namespace-qualifiziert aufgerufen: `/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()` statt `/OracleState/GetProcessState()`; `@odata.context` zeigt auf `com.sap.gateway.srvd_a2x...` | SAP OData V4 akzeptiert bound Functions nur mit voll qualifiziertem Namen; unqualifizierte Form liefert HTTP 400 („Invalid key predicate") |
| 2026-08-10 | §3.3 Response | Beispiel durch reale, verifizierte Antwort ersetzt | Verifikation erfolgreich |
| 2026-08-10 | §3.2 Entity Set | `GET /OracleState` liefert aktuell HTTP 501 (Query-Provider ohne Paging-Implementierung); Function-Aufruf (3.3) funktioniert vollständig | Für den Durchstich irrelevant (nur Function ist Oracle-Schnittstelle); Paging-Ergänzung optional später |
| 2026-08-15 | §5 Smart Contract | Middleware→Smart-Contract ohne EIP-712-Signatur über die Nutzdaten umgesetzt (nur `msg.sender`-Prüfung gegen eine feste Oracle-Adresse), obwohl das vom Autor benannte Referenzprojekt `vehicle-escrow` dafür ein signiertes Push-Oracle-Muster (EIP-712) zeigt | Bewusste Scope-Entscheidung des Autors: für den technischen Durchstich reicht der Nachweis, dass der Zustand den Contract erreicht; die kryptografische Attestierung kommt erst mit dem eigentlichen Use Case und wird dann SAP-seitig signiert, nicht middleware-seitig |
| 2026-08-15 | §1 Architekturdiagramm / §5 Prosa | „Smart Contract fragt Zustand ab" ist technisch nicht realisierbar (Solidity-Contracts können keine ausgehenden HTTP-Aufrufe tätigen); realisiert ist ein Push von der Middleware aus, die selbst einen Chain-Client besitzt und die Transaktion sendet — kein separates Relay-Skript | Faktische Präzisierung der Architekturbeschreibung, kein inhaltlicher Bruch mit dem dokumentierten Zielbild |
