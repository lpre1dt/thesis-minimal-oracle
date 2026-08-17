# Thesis Minimal Middleware (CAP-Oracle)

CAP-Middleware fuer den technischen Durchstich der Masterarbeit (Lukas Preidt).

Fragt den Prozesszustand beim SAP-RAP-Service `ZSB_MINIMAL_ORACLE` (X21) ab und
stellt ihn dem Smart Contract als CAP-Function bereit.

```
Smart Contract  ──►  GET /odata/v4/oracle/getProcessState()
                         │
                         ▼
                 CAP-Middleware (lokal, Node.js)
                         │  cds.connect.to('ZSB_MINIMAL_ORACLE0001')
                         ▼
                 SAP X21  GET .../OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()
                          (OData V4, Basic Auth — bound Functions nur namespace-qualifiziert)
```

## Start

```sh
npm install
npm start        # bzw. npm run watch
```

> X21 nutzt ein Zertifikat aus der System-CA-Store — daher startet die App mit
> `NODE_OPTIONS=--use-system-ca` (bereits im npm-Script enthalten).

Dann:

- Function: `GET http://localhost:4004/odata/v4/oracle/getProcessState()`
  → `{ "value": true }`
- Metadaten: `GET http://localhost:4004/odata/v4/oracle/$metadata`

## Konfiguration S/4-Anbindung

- `package.json` → `cds.requires.ZSB_MINIMAL_ORACLE0001` (URL, Pfad, Basic Auth)
- `.env` (nicht committet) → Benutzer/Passwort:
  ```
  cds.requires.ZSB_MINIMAL_ORACLE0001.credentials.username=...
  cds.requires.ZSB_MINIMAL_ORACLE0001.credentials.password=...
  ```

Das externe Modell in `srv/external/` ist handgeschrieben nach
`docs/TECHNISCHER_DURCHSTICH.md` Abschnitt 3 und gegen das publizierte
`$metadata` verifiziert (ein `cds import` waere jederzeit nachholbar).

## Fehlerverhalten

| S/4-Status | Middleware-Antwort |
| --- | --- |
| Service nicht erreichbar / nicht publiziert (404) | HTTP 502 (technischer Fehler, NICHT `false`) |
| `ProcessState = false` | `{ "value": false }` (fachlich: Zustand nicht eingetreten) |
| Auth fehlgeschlagen (401/403) | HTTP 502 mit S/4-Fehlermeldung |

## Umsetzungsstatus

- [x] Middleware implementiert (Funktion + S/4-Anbindung + Fehler-Mapping)
- [x] RAP-Service in X21 publiziert (SRVB `ZSB_MINIMAL_ORACLE`)
- [x] **End-to-End verifiziert:** `GET /odata/v4/oracle/getProcessState()` →
      `{ "value": true }` (HTTP 200) — Zustand kommt live aus X21.

> Hinweis: SAP OData V4 ruft bound Functions nur namespace-qualifiziert auf —
> der Aufrufpfad ist `/OracleState/com.sap.gateway.srvd_a2x.zsd_minimal_oracle.v0001.GetProcessState()`.
