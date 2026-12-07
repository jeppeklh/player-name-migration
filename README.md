# Skemamigration under en rullende opdatering

Eksamensprojekt i **Databaser for Udviklere**. En spiller skal kunne skifte navn i spillet og beholde sit brugernavn til login. Projektet viser, hvordan kolonnen `display_name` kan indføres i PostgreSQL under et kort skrivestop eller trinvist under drift. To SQL-scripts udfører de databasekald, som hver version af AccountService bruger til at læse og oprette konti.

![GameClient sender oprettelser til AccountService v1 eller v2, som begge skriver til players i PostgreSQL.](docs/arkitektur.png)

## Hvornår kan en spiller oprette en konto?

| Databasefase | AccountService v1 | AccountService v2 |
| --- | --- | --- |
| Under skrivestoppet | Afvist | Afvist |
| Efter genåbningen med `display_name` obligatorisk | Afvist | Oprettet |
| Under trinvis migration med `display_name` valgfri | Oprettet | Oprettet |

Efter første backfill kunne v1 stadig oprette en konto uden `display_name`. Først efter sidste oprettelse fra v1 og en ny backfill kunne PostgreSQL håndhæve `NOT NULL` uden at afbryde oprettelser.

[Resultater fra PostgreSQL](docs/databaseudfald.txt)

## SQL og test

- [Spillertabel og startdata](sql/start.sql) · [SQL-kald fra v1](sql/clients/old.sql) og [v2](sql/clients/new.sql)
- [Expand](sql/migrations/01_expand.sql) → [Backfill](sql/migrations/02_backfill.sql) → [Contract](sql/migrations/03_contract.sql)
- [Test af begge migrationsstrategier](sql/experiment.sh)

## Kør projektet

Kør fra projektmappen med Bash og en kørende Docker Engine.

| Kommando | Output |
| --- | --- |
| `./run.sh` | Alle databaseudfald og kontroller |
| `./demo.sh` | Udvalgte resultater fra den trinvise migration |
