# Labour values from FIGARO: provenance

> Source: Eurostat, EU inter-country input-output tables at basic
> prices, industry by industry (FIGARO; dataflows
> `NAIO_10_FCP_II1`, `NAIO_10_FCP_II2`, `NAIO_10_FCP_II3`, `NAIO_10_FCP_II4`), and hours worked by everyone employed
> (`NAMA_10_A64_E`, `THS_HW`, `EMP_DC`), extracted 2026-12-07
> from the SDMX dissemination API.

Eurostat data are reusable under the Commission's reuse policy
(Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
indicate changes. The changes made here are listed below. The FIGARO
table itself is not redistributed: only results derived from it.

Built by `data/build_figaro_labor_values.jl`. The table is summed to
the 23 groups of the value-transfer test (`data/figaro_groups.jl`:
the NACE sections, J split into J58-J60, J61 and J62_J63, C into C20
and `C_other`; section U and final demand dropped) for the 27 EU
countries. Output is each column's total (inputs from every country,
value added and taxes). `figaro_labor_values.csv` holds, by country
(`geo`), group (`section`) and year:

- `output`: gross output at basic prices, million euros;
- `hours`: hours worked, thousand;
- `lambda_eu`: labour value with the labour embodied in inputs from
  every EU country, `λ(I − A) = l` over the EU's 27 × 23
  country-groups (`international_labor_values`), thousand hours per
  million euros (hours per thousand euros);
- `lambda_domestic`: the same with inputs from other countries,
  inside the EU or not, carrying no labour;
- `foreign_share`: the share of `lambda_eu` worked in other EU
  countries;
- `nonEU_content`, `nonEU_content_domestic`: inputs imported from
  outside the EU (and, for the domestic variant, from other EU
  countries too), direct and indirect, per unit of output;
- `eu_y`, `dom_y`: net output of the EU and of the domestic system
  (final use and sales outside the system); negative in
  50 EU and 0 domestic
  country-group-years, where inventories were drawn down (sections:
  B, J58-J60); the
  identities hold there too, but those subsystems are not quantities
  of output;
- `W`, `profit`: FIGARO's compensation of employees (`D1`) and gross
  operating surplus and mixed income (`B2A3G`), million euros;
- `eu_L`, `eu_W`, `eu_profit`: hours, wages and profit of the
  group's vertically integrated subsystem in the EU system (its
  whole EU supply chain; `international_transfers`), and `eu_s_own`,
  `eu_s_common` the surplus value the subsystem's hours produce,
  valued at the MELT of the country where each hour is worked
  (`(W + profit)/hours`, country by country) or at the EU's;
- `dom_*`: the same over the domestic system (inputs from other
  countries outside it).

The transfer of a subsystem is `profit − s`; it sums to zero over
the EU under either MELT, and country by country in the domestic
system with own MELTs. Value added is `W + profit`: taxes on
production are left out.

Inputs from outside the EU carry no labour, because Eurostat
publishes hours for EU countries only. `figaro_embodied_hours.csv`
splits `lambda_eu` by the country where the hours were worked (one
column per EU country). Values are stored to six significant
figures.

Hours missing from `NAMA_10_A64_E` were imputed: within C and J,
from the section's hours split by output among the missing
industries; otherwise from the EU's hours per unit of output of the
group that year. The imputations (189 country-group-years):

| country | group | rule | years |
|---|---|---|---|
| EE | C20 | share of C by output | 2010–2024 |
| EE | C_other | share of C by output | 2010–2024 |
| EE | J58-J60 | residual of J by output | 2010–2024 |
| EE | J61 | residual of J by output | 2010–2024 |
| EE | J62_J63 | residual of J by output | 2010–2024 |
| EE | T | EU hours per unit of output | 2010–2024 |
| LU | J62_J63 | residual of J by output | 2010–2024 |
| MT | B | EU hours per unit of output | 2010–2024 |
| MT | C20 | share of C by output | 2010–2018 |
| MT | C_other | share of C by output | 2010–2018 |
| MT | D | EU hours per unit of output | 2010–2024 |
| MT | J61 | residual of J by output | 2010–2019 |
| MT | J62_J63 | residual of J by output | 2010–2019 |
| SE | C20 | share of C by output | 2010–2024 |
| SE | C_other | share of C by output | 2010–2024 |
