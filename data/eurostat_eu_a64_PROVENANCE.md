# Eurostat A64 industries inside sections J and C: provenance

> Source: Eurostat, national accounts (ESA 2010) by industry, extracted
> 2026-12-06 from the SDMX dissemination API; capital-stock
> shares for Germany, Spain and Denmark from EUKLEMS & INTANProd
> (see `euklems_capital_shares_PROVENANCE.md`).

Eurostat data are reusable under the Commission's reuse policy
(Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
indicate changes. The changes made here are listed below.

`eurostat_eu_a64.csv` holds four A64 industries, one row per country
(`geo`), industry and year, for the 26 countries and the years of
`eurostat_eu_sectors.csv`: J58-J60 (publishing, audiovisual and
broadcasting), J61 (telecommunications), J62_J63 (computer
programming, consultancy and information services) and C20
(chemicals). `section` is the NACE section each belongs to. The
sections themselves are in `eurostat_eu_sectors.csv`;
`split_sections` (`src/value_transfers.jl`) replaces a section by
its industries where they are complete. Built by
`data/build_eurostat_a64.jl` with the package's own parser, the
same dataflows and keys as the section extract. Values are stored to
six significant figures.

**Missing values.** Every series is optional: a value Eurostat
doesn't publish is left empty. Flows and employment are published
almost everywhere; the capital stock below the section is published
by 13 countries (AT, BE, BG, CZ, EL, FI, FR, IT, LV, NL, PT, SE, SK;
LU in part).

**Capital from EUKLEMS shares.** For Germany, Spain and Denmark,
which publish the capital stock of sections J and C but not of their
industries, `capital_stock` is the EUKLEMS share of the industry in
its section (`euklems_capital_shares.csv`, to 2021) times Eurostat's
stock of the section in `eurostat_eu_sectors.csv`.
`capital_source` is `eurostat`, `euklems_share` or empty;
277 of the 3064 rows use a share. In those rows `capital_IPP`
(intellectual property products) is likewise KLEMS's IPP share
(`share_IPP`) times Eurostat's IPP stock of the section; the stocks
at the previous year's prices (`capital_pyr`, `capital_IPP_pyr`)
are Eurostat's only. `capital_pyr` of year t minus `capital_stock`
of t−1 is net investment in volume at the prices of t−1, and
`GFCF_IPP` is the part of `GFCF` in intellectual property.

**Consistency.** Where all three J industries are published, their
GVA adds up to section J's in the section extract within
9.0e-04 (relative).

| column | dataflow | key | content | values |
|---|---|---|---|---|
| `GVA` | `NAMA_10_A64` | `A.CP_MEUR..B1G.<geo>` | gross value added, current prices, million euros | 2954 of 3064 |
| `compensation` | `NAMA_10_A64` | `A.CP_MEUR..D1.<geo>` | compensation of employees, current prices, million euros | 2954 of 3064 |
| `CFC` | `NAMA_10_A64` | `A.CP_MEUR..P51C.<geo>` | consumption of fixed capital, current prices, million euros | 2954 of 3064 |
| `GFCF` | `NAMA_10_A64_P5` | `A.CP_MEUR..N11G.P51G.<geo>` | gross fixed capital formation, all fixed assets, current prices, million euros | 2228 of 3064 |
| `capital_stock` | `NAMA_10_NFA_ST` | `A.CRC_MEUR..N11N.<geo>` | net fixed capital stock, current replacement cost, million euros (end of year) | 1953 of 3064 |
| `capital_IPP` | `NAMA_10_NFA_ST` | `A.CRC_MEUR..N117N.<geo>` | net capital stock of intellectual property products, current replacement cost, million euros (end of year) | 1953 of 3064 |
| `capital_pyr` | `NAMA_10_NFA_ST` | `A.PYR_MEUR..N11N.<geo>` | net fixed capital stock at the previous year's prices, million euros (end of year) | 1661 of 3064 |
| `capital_IPP_pyr` | `NAMA_10_NFA_ST` | `A.PYR_MEUR..N117N.<geo>` | net capital stock of intellectual property products at the previous year's prices, million euros (end of year) | 1661 of 3064 |
| `GFCF_IPP` | `NAMA_10_A64_P5` | `A.CP_MEUR..N117G.P51G.<geo>` | gross fixed capital formation in intellectual property products, current prices, million euros | 2216 of 3064 |
| `employment` | `NAMA_10_A64_E` | `A.THS_PER..EMP_DC.<geo>` | total employment, domestic concept, thousand persons | 3000 of 3064 |
| `employees` | `NAMA_10_A64_E` | `A.THS_PER..SAL_DC.<geo>` | employees, domestic concept, thousand persons | 3000 of 3064 |
| `hours` | `NAMA_10_A64_E` | `A.THS_HW..EMP_DC.<geo>` | hours worked by total employment, domestic concept, thousand hours | 2904 of 3064 |
| `hours_employees` | `NAMA_10_A64_E` | `A.THS_HW..SAL_DC.<geo>` | hours worked by employees, domestic concept, thousand hours | 2904 of 3064 |
