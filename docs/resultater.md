# Resultater fra skemamigrationen

På PostgreSQL 17.12 kunne begge versioner af AccountService oprette spillere, så længe `display_name` var valgfri. Da kolonnen blev obligatorisk, kunne v1 stadig finde eksisterende konti, men nye oprettelser gennem v1 blev afvist.

## Hvilke oprettelser lykkedes?

Begge migrationsforløb startede med de samme to konti. V1 sendte kun brugernavnet ved oprettelse. V2 sendte også spillerens valgte navn.

| Tidspunkt | AccountService v1 | AccountService v2 |
| :--- | :--- | :--- |
| Før kolonnen blev tilføjet | Oprettet | Afvist · kolonnen manglede |
| Under skrivestoppet | Afvist · skriveadgang lukket | Afvist · skriveadgang lukket |
| Efter genåbningen | Afvist · navnet manglede | Oprettet |
| Under trinvis migration, mens kolonnen var valgfri | Oprettet | Oprettet |
| Efter trinvis migration med `NOT NULL` | Afvist · navnet manglede | Oprettet |

## Hvorfor var én backfill utilstrækkelig?

Efter første backfill manglede **0 konti** et navn. V1 oprettede derefter konto 3 med brugernavnet `konto_03`. Tabellen viser, hvad der var gemt på den konto, og hvad v2 returnerede ved opslag.

| Konto 3 | Lige efter oprettelsen | Efter sidste backfill |
| :--- | :--- | :--- |
| Gemt i `display_name` | `NULL` | `konto_03` |
| Navn returneret af v2 | `konto_03` | `konto_03` |
| Konti uden navn i hele tabellen | 1 | 0 |

V2 brugte brugernavnet som reserveværdi. Derfor gav opslaget samme svar før og efter den sidste backfill.

## Hvad blev afvist, da rækkefølgen blev byttet om?

| Rækkefølge efter første backfill | Udfald |
| :--- | :--- |
| V1 oprettede konto 3, derefter blev `NOT NULL` forsøgt indført | Kontoen blev oprettet. PostgreSQL afviste skemaændringen, fordi rækken indeholdt `NULL`. |
| `NOT NULL` blev indført, derefter forsøgte v1 at oprette konto 3 | Skemaændringen lykkedes. PostgreSQL afviste oprettelsen, og ingen række blev gemt. |

PostgreSQL gav samme fejlkode (`23502`) i begge forløb. Kravet kunne indføres uden at afvise en oprettelse, da v1 var udfaset, sidste backfill var kørt, og optællingen igen viste nul manglende navne.

## Beholdt spilleren sit login?

Ja. Efter navneskiftet fandt opslaget på `konto_01` stadig **spiller-ID 1**, og den sidste backfill bevarede spillerens valgte navn. I begge slutskemaer kunne to konti dele navn i spillet. PostgreSQL afviste et forsøg på at genbruge samme brugernavn (`23505`).

[SQL-kontroller](../sql/experiment.sh) · [Fuld kørselslog](databaseudfald.txt)
