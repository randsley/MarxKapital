# FIGARO domestic input-output blocks: provenance

> Source: Eurostat, EU inter-country input-output tables at basic
> prices, industry by industry (FIGARO; dataflows
> `NAIO_10_FCP_II1`, `NAIO_10_FCP_II2`, `NAIO_10_FCP_II3`, `NAIO_10_FCP_II4`), and output at basic prices (`P1`) from
> `NAMA_10_A64`, extracted 2026-12-07 from the SDMX dissemination API.

Eurostat data are reusable under the Commission's reuse policy
(Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
indicate changes. The changes made here are listed below.

`figaro_domestic.csv` holds, for each country (`geo`) and year, the
domestic block of the country's input-output table (inputs produced
in the country and used by its industries, million euros), summed to
the groups of the value-transfer test: the NACE sections, with J
split into J58-J60, J61 and J62_J63 and C into C20 and `C_other`
(the rest of C). Section U and FIGARO's final-demand columns are
dropped. Each row is a supplier (`row`), each group column a user.
Below the 23 supplier rows come FIGARO's value-added
and tax rows of the same columns (`D1` compensation of employees,
`B2A3G` operating surplus and mixed income, gross, `D29X39` other
net taxes on production, `D21X31` net taxes on products, `OP_RES`
and `OP_NRES` purchases of residents abroad and of non-residents),
and `P1`, output at basic prices from the national accounts (equal
to FIGARO's column totals). Imported inputs are the residual,
`P1` less every other row. Built by `data/build_figaro_domestic.jl`.
Values are stored to six significant figures.

Imported inputs come out below −0.1% of output in 53 of
8485 country-year-groups.

| country | years |
|---|---|
| AT | 2010–2024 |
| BE | 2010–2024 |
| BG | 2010–2024 |
| CY | 2010–2024 |
| CZ | 2010–2024 |
| DE | 2010–2024 |
| DK | 2010–2024 |
| EE | 2010–2024 |
| EL | 2010–2024 |
| ES | 2010–2024 |
| FI | 2010–2024 |
| FR | 2010–2024 |
| HR | 2010–2024 |
| HU | 2010–2024 |
| IE | 2010–2024 |
| IT | 2010–2024 |
| LT | 2010–2024 |
| LU | 2010–2024 |
| LV | 2010–2024 |
| NL | 2010–2024 |
| PL | 2010–2024 |
| PT | 2010–2024 |
| RO | 2010–2024 |
| SE | 2010–2024 |
| SI | 2010–2024 |
| SK | 2010–2024 |
