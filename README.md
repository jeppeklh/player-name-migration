# Skift navn i spillet og behold brugernavnet

Et PostgreSQL-forsøg til Databaser for udviklere. AccountService er casens navn for den del af backenden, der håndterer oprettelse, opslag og navneskift. GameClient er klienten, som sender anmodningen til AccountService. I forsøget udføres serviceversionernes SQL direkte af to scripts i PostgreSQL. AccountService v1 er den oprindelige version, og v2 er versionen med et særskilt felt til navnet i spillet. Begge bruger samme login til opslag. AccountService v2 kan desuden gemme spillerens valgte navn i et separat felt. Forsøget sammenligner et kort skrivestop med en rullende opdatering, hvor v1 kan oprette konti efter første backfill.

## Gentag forsøget

Kør fra projektmappen med Bash og en kørende Docker Engine. Første kørsel kræver adgang til imaget `postgres:17`. Forsøget starter en midlertidig container uden netværk og viser serverversion og udfald i terminalen.

```sh
./run.sh
```

Hver kørsel opretter en frisk PostgreSQL-instans og tre forsøgsdatabaser. Scriptet sammenholder rækker og SQLSTATE-fejlkoder med forventningerne. Kommandoen afsluttes med status 0 og teksten »Alle kontroller bestod«, når alle kontroller lykkes. [Gemt databaseoutput](docs/databaseudfald.txt) · [Figurer til oplægget](docs/figurer.pdf).

## Demonstration til eksamen

Åbn [figurerne](docs/figurer.pdf) på side 1. Vis konto 1 i tabellen `players` før og efter navneskiftet. På side 2 viser arkitekturen, hvorfor to versioner af AccountService skal kunne bruge samme tabel under opdateringen. Gå til tidslinjerne på side 3, når du sammenligner skrivestop og expand/contract. Skift til terminalen, når du har forklaret, at v1 kan oprette en konto efter første backfill. Kør fra projektmappen.

```sh
./demo.sh
```

Dette kører hele forsøget på friske data og viser et kort udsnit i terminalen. Find først de to linjer for konto 3. Det nye SQL-opslag returnerer login som navn, mens tabellen indeholder `NULL`. Forklar derefter, hvorfor PostgreSQL afviser det nye krav. Når den sidste optælling viser nul, skift til side 4 og sammenlign opslag og oprettelse i blokken for AccountService v1. Side 5 viser de gemte udfald, hvis livekørslen ikke er tilgængelig.

## Opstilling

- [Fælles startdata](sql/start.sql) giver hver database en spillertabel med ét eksisterende login. Før hver migration opretter v1 konto nummer to. Begge forløb starter således med de samme to konti.
- [AccountService v1](sql/clients/old.sql) gemmer brugernavnet i `username`. I v1 bruges det både ved login og som det navn, andre spillere ser. [AccountService v2](sql/clients/new.sql) skriver begge navne, kan ændre navnet i spillet og bruger login som reserveværdi ved opslag. Begge scripts forbinder som databaserollen `game_client`.
- [Forsøgsforløbet](sql/experiment.sh) afvikler SQL-kaldene og kører de samme [tre migrationsskridt](sql/migrations) som databaseejer. Alle SQL-kald afsluttes før næste trin. Dermed kan en bestemt sen skrivning reproduceres.

## Resultater på PostgreSQL 17.12

| Fase | Opslag v1 | Oprettelse v1 | Opslag v2 | Oprettelse v2 |
| --- | --- | --- | --- | --- |
| Før udvidelse | OK | OK | Mangler kolonne | Mangler kolonne |
| Skrivestop, efter skemaændringen og før genåbning | OK | Adgang afvist | OK | Adgang afvist |
| Trinvis, mens feltet er valgfrit | OK | OK | OK | OK |
| Slutskema i begge forløb | OK | Navn kræves | OK | OK |

**Skrivestop.** Databaseejeren fjerner databaserollens skriveadgang, ændrer skemaet i én transaktion og giver adgangen tilbage. Under stoppet får begge serviceversioner SQLSTATE `42501` ved oprettelse. Efter genåbning får kun v1 en fejl ved oprettelse, nu `23502` for en manglende værdi i navnefeltet. Et reelt spil kunne bede brugeren prøve igen. Forsøget har ingen kø eller automatisk genforsøg.

**Trinvis migration.** Efter første backfill har alle konti en værdi i det nye felt. En sen oprettelse fra v1 giver én manglende værdi, selv om det nye SQL-opslag returnerer login som navn. Et forsøg på at skærpe kravet fejler. Efter udfasning af gamle skrivninger udfylder sidste backfill den sene konto og bevarer det selvvalgte navn på konto 1. I det omvendte kontrolforløb skærpes kravet, mens nul værdier mangler. Nu er det den sene oprettelse, som fejler. Begge fejl har SQLSTATE `23502`.

**Afgrænsning.** At udfase gamle skrivninger betyder her, at sidste SQL-kald fra v1 er afsluttet, og forsøget ophører med at sende flere. Efter stramningen er ét gammelt oprettelsesforsøg en eksplicit rollback-test. I produktion kræver udfasning kontrol over alle kilder til skrivninger og igangværende transaktioner. Forsøget måler hverken varighed af låse, produktionsnedetid eller godkendelse af adgangskoder.
