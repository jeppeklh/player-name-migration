# Skemamigration under en rullende opdatering

Eksamensprojekt i **Databaser for Udviklere**. En spiller skal kunne skifte navn i spillet og beholde sit brugernavn til login. Forsøget sammenligner et kort skrivestop med en trinvis migration i PostgreSQL, mens to versioner af AccountService bruger samme spillertabel.

[Resultater fra PostgreSQL](docs/databaseudfald.txt) · [Datamodel, arkitektur og migrationstidslinje (PDF)](docs/figurer.pdf)

## Hvornår kan en spiller oprette en konto?

| Databasefase | AccountService v1 | AccountService v2 |
| --- | --- | --- |
| Under skrivestoppet | Afvist | Afvist |
| Efter genåbningen med `display_name` obligatorisk | Afvist | Oprettet |
| Under trinvis migration med `display_name` valgfri | Oprettet | Oprettet |

Efter første backfill kunne v1 stadig oprette en konto uden `display_name`. Først efter sidste oprettelse fra v1 og en ny backfill kunne PostgreSQL håndhæve `NOT NULL` uden at afbryde oprettelser.

## Forsøgets filer

- [Spillertabel og startdata](sql/start.sql) · [SQL-kald fra v1](sql/clients/old.sql) og [v2](sql/clients/new.sql)
- [Expand](sql/migrations/01_expand.sql) → [Backfill](sql/migrations/02_backfill.sql) → [Contract](sql/migrations/03_contract.sql)
- [Forsøgsforløb og kontroller](sql/experiment.sh) for begge strategier og kontrolkørslen med omvendt rækkefølge

## Kør forsøget

Kør fra projektmappen med Bash og en kørende Docker Engine.

| Kommando | Output |
| --- | --- |
| `./run.sh` | Alle databaseudfald og kontroller |
| `./demo.sh` | Samme forsøg med forkortet output for den trinvise migration |
