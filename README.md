# Adskillelse af login og visningsnavn

Et PostgreSQL-forsøg til Databaser for udviklere. Spillet sender anmodninger til backenden, som læser og skriver i PostgreSQL. Forsøget afprøver to versioner af backendens SQL med hvert sit script. Begge bruger samme login til opslag. Den nye version kan desuden gemme et særskilt visningsnavn. Forsøget sammenligner et kort skrivestop med en rullende opdatering, hvor den gamle backendkode kan oprette konti efter første backfill.

## Gentag forsøget

Kør fra projektmappen med Bash og en kørende Docker Engine. Første kørsel kræver adgang til imaget `postgres:17`. Forsøget starter en midlertidig container uden netværk og viser serverversion og udfald i terminalen.

```sh
./run.sh
```

Hver kørsel opretter en frisk PostgreSQL-instans og tre forsøgsdatabaser. Scriptet sammenholder rækker og SQLSTATE-fejlkoder med forventningerne. Kommandoen afsluttes med status 0 og teksten »Alle kontroller bestod«, når alle kontroller lykkes. [Gemt databaseoutput](docs/databaseudfald.txt) · [Figurer til oplægget](docs/figurer.pdf).

## Demonstration til eksamen

Åbn [figurerne](docs/figurer.pdf) på side 1 og forklar de to tidslinjer. Skift til terminalen, når du har forklaret, at den gamle backendkode kan oprette en konto efter første backfill. Kør fra projektmappen.

```sh
./demo.sh
```

Dette kører hele forsøget på friske data og viser et kort udsnit i terminalen. Find først de to linjer for konto 3. Det nye SQL-opslag returnerer login som navn, mens tabellen indeholder `NULL`. Forklar derefter, hvorfor PostgreSQL afviser det nye krav. Når den sidste optælling viser nul, skift til side 2 og sammenlign gammel læsning og oprettelse. Side 3 viser de gemte udfald, hvis livekørslen ikke er tilgængelig.

## Opstilling

- [Fælles startdata](sql/start.sql) giver hver database en spillertabel med ét eksisterende login. Før hver migration opretter den gamle backendkode konto nummer to. Begge forløb starter således med de samme to konti.
- [Gammel backendkode](sql/clients/old.sql) læser og skriver kun `username`. [Ny backendkode](sql/clients/new.sql) skriver begge navne, kan ændre visningsnavnet og bruger login som reserveværdi ved opslag. Begge scripts forbinder som databaserollen `game_client`.
- [Forsøgsforløbet](sql/experiment.sh) afvikler SQL-kaldene og kører de samme [tre migrationsskridt](sql/migrations) som databaseejer. Alle SQL-kald afsluttes før næste trin. Dermed kan en bestemt sen skrivning reproduceres.

## Resultater på PostgreSQL 17.12

| Fase | Gammelt opslag | Gammel oprettelse | Nyt opslag | Ny oprettelse |
| --- | --- | --- | --- | --- |
| Før udvidelse | OK | OK | Mangler kolonne | Mangler kolonne |
| Skrivestop, efter skemaændringen og før genåbning | OK | Adgang afvist | OK | Adgang afvist |
| Trinvis, mens feltet er valgfrit | OK | OK | OK | OK |
| Slutskema i begge forløb | OK | Kræver visningsnavn | OK | OK |

**Skrivestop.** Databaseejeren fjerner databaserollens skriveadgang, ændrer skemaet i én transaktion og giver adgangen tilbage. Under stoppet får begge backendversioner SQLSTATE `42501` ved oprettelse. Efter genåbning får kun den gamle backendkode en fejl ved oprettelse, nu `23502` for manglende visningsnavn. Et reelt spil kunne bede brugeren prøve igen. Forsøget har ingen kø eller automatisk genforsøg.

**Trinvis migration.** Efter første backfill mangler nul konti et visningsnavn. En sen oprettelse fra den gamle backendkode giver én manglende værdi, selv om det nye SQL-opslag returnerer login som navn. Et forsøg på at skærpe kravet fejler. Efter udfasning af gamle skrivninger udfylder sidste backfill den sene konto og bevarer det selvvalgte navn på konto 1. I det omvendte kontrolforløb skærpes kravet, mens nul værdier mangler. Nu er det den sene oprettelse, som fejler. Begge fejl har SQLSTATE `23502`.

**Afgrænsning.** At udfase gamle skrivninger betyder her, at sidste SQL-kald fra den gamle backendkode er afsluttet, og forsøget ophører med at sende flere. Efter stramningen er ét gammelt oprettelsesforsøg en eksplicit rollback-test. I produktion kræver udfasning kontrol over alle kilder til skrivninger og igangværende transaktioner. Forsøget måler hverken varighed af låse, produktionsnedetid eller godkendelse af adgangskoder.
