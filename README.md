# Skemamigration under en rullende opdatering

Eksamensprojekt i **Databaser for Udviklere**. En spiller skal kunne skifte navn i spillet og beholde sit brugernavn til login. Projektet viser, hvordan kolonnen `display_name` kan indføres i PostgreSQL under et kort skrivestop eller trinvist under drift. To SQL-scripts udfører de databasekald, som hver version af AccountService bruger til at læse og oprette konti.

[Arkitekturdiagram](docs/arkitektur.png) · [Resultater fra PostgreSQL](docs/resultater.md)

## Hvornår kan en spiller oprette en konto?

| Databasefase | AccountService v1 | AccountService v2 |
| --- | --- | --- |
| Under skrivestoppet | Afvist | Afvist |
| Efter genåbningen med `display_name` obligatorisk | Afvist | Oprettet |
| Under trinvis migration med `display_name` valgfri | Oprettet | Oprettet |

Efter første backfill kunne v1 stadig oprette en konto uden `display_name`. Først efter sidste oprettelse fra v1 og en ny backfill kunne PostgreSQL håndhæve `NOT NULL` uden at afbryde oprettelser.

## SQL og test

- [Spillertabel](database/schema.sql) · [Startdata](database/seed.sql) · [SQL-kald fra v1](clients/account-service-v1.sql) og [v2](clients/account-service-v2.sql)
- [Expand](database/migrations/01_expand.sql) → [Backfill](database/migrations/02_backfill.sql) → [Contract](database/migrations/03_contract.sql)
- [Kort skrivestop](tests/write-pause.sh) · [Trinvis migration](tests/rolling-migration.sh) · [Omvendt rækkefølge](tests/reversed-order.sh)

## Kør projektet

Kør fra projektmappen med Bash og en kørende Docker Engine.

| Kommando | Output |
| --- | --- |
| `./run.sh` | Alle resultater og kontroller |
| `./demo.sh` | Udvalgte resultater fra den trinvise migration |
