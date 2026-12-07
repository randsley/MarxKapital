# Net capital stock by asset: provenance

> Source: Eurostat, `NAMA_10_NFA_ST` (cross-classification of fixed
> assets by industry and by asset, stocks), net stocks at current
> replacement cost, million euros, end of year, extracted
> 2026-12-07 from the SDMX dissemination API.

Eurostat data are reusable under the Commission's reuse policy
(Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
indicate changes. The changes made here are listed below.

`eurostat_eu_assets.csv` holds, for the countries and years of
`eurostat_eu_sectors.csv`, the net capital stock of each NACE
section and of the A64 industries J58-J60, J61, J62_J63, C20 (`industry`)
by type of asset, for the Sraffian benchmark of the value-transfer
test: `capital_by_producer` (`src/value_transfers.jl`) maps each
asset to the industry that produces it to build a capital matrix.
A stock Eurostat doesn't publish is left empty, and a row with no
value at all is dropped. Built by `data/build_eurostat_assets.jl`.
Values are stored to six significant figures.

| column | asset | content | values |
|---|---|---|---|
| `total` | `N11N` | all fixed assets | 16230 of 16298 |
| `construction` | `N11KN` | dwellings and other buildings and structures | 15660 of 16298 |
| `machinery` | `N11MN` | machinery and equipment and weapons systems (transport, ICT, other) | 16221 of 16298 |
| `cultivated` | `N115N` | cultivated biological resources | 14878 of 16298 |
| `IPP` | `N117N` | intellectual property products | 16153 of 16298 |
| `RD` | `N1171N` | research and development | 12486 of 16298 |
| `software` | `N1173N` | computer software and databases | 11957 of 16298 |
