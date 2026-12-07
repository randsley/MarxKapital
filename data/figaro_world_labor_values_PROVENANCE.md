# Labour values over FIGARO's world table: provenance

> Sources: Eurostat, EU inter-country input-output tables at basic
> prices, industry by industry (FIGARO; `NAIO_10_FCP_II1`, `NAIO_10_FCP_II2`, `NAIO_10_FCP_II3`, `NAIO_10_FCP_II4`) and
> hours worked (`NAMA_10_A64_E`); OECD, Trade in Employment (TiM),
> 2025 edition (`DSD_TIM_2025@DF_TIM_2025`, `EMPN`); ILO, modelled
> estimates (`DF_EMP_2EMP_SEX_ECO_NB`, `DF_HOW_2EMP_SEX_NB`,
> `DF_HOW_2TOT_SEX_NB`). Extracted 2026-12-07 from the
> institutions' SDMX APIs.

Eurostat data are licensed CC BY 4.0 (Decision 2011/833/EU), OECD
data under the OECD's terms (CC BY 4.0), ILO data under the ILO's
terms of use (CC BY 4.0): credit the sources and indicate changes.
The changes are listed below. The FIGARO table itself is not
redistributed: only results derived from it.

Built by `data/build_figaro_world_labor_values.jl`. The system is
FIGARO's whole table, 50 areas (the 27 EU countries,
AR, AU, BR, CA, CH, CN, ID, IN, JP, KR, MX, NO, RU, SA, TR, UK, US, ZA, AL, ME, MK, RS and the rest of the world,
`WRL_REST`) × the 23 groups of the test, 2010–2022
(the OECD's employment ends in 2022).

Hours worked (thousand): the EU's from Eurostat, with the
imputations of `figaro_labor_values_PROVENANCE.md`; elsewhere,
persons employed times the ILO's modelled mean weekly hours per
employed person × 52, the same in every industry of a country (an
assumption). Persons employed come from the OECD's TiM for its
countries; from the ILO's modelled employment by ISIC section for
the Western Balkans; and, for the rest of the world, from the ILO's
world employment by section less every FIGARO country's, at the rest
of the world's hours per person (world total weekly hours less the
FIGARO countries', over its employment). C20 and J's three
industries, where a source has no figure, are split from the section
by output; a section a source lacks comes from the ILO.

`figaro_world_labor_values.csv`, by area (`geo`), group (`section`)
and year: `output` (million euros), `hours` (thousand), `lambda`
(thousand hours per million euros, with the labour of every area),
`foreign_share` (the share of `lambda` worked in other areas),
`nonEU_share` (worked outside the EU), net output `y`, FIGARO's
compensation `W` and gross operating surplus and mixed income
`profit`, and the group's vertically integrated subsystem over the
world (`L_sub`, `W_sub`, `profit_sub`, `s_own` at the MELT of the area
where each hour is worked, `s_common` at the world's;
`international_transfers`), and the same subsystem with every
area's wages and profit valued at purchasing-power parities
(divided by its price level, `data/world_price_levels.csv`):
`W_sub_ppp`, `profit_sub_ppp` and `s_common_ppp` at the world MELT
so measured. `figaro_world_embodied_hours.csv` splits
`lambda` by the area where the hours were worked, for the EU's rows.
Values are stored to six significant figures.

Sources of persons employed, by area:

| area | source | groups |
|---|---|---|
| AL | ILO section | A B D E F G H I K L M N O P Q R S T |
| AL | ILO section, C split by output | C20 C_other |
| AL | ILO section, J split by output | J58-J60 J61 J62_J63 |
| AR | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| AU | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| BR | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| CA | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| CH | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| CN | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| ID | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| IN | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| JP | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| KR | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| ME | ILO section | A B D E F G H I K L M N O P Q R S T |
| ME | ILO section, C split by output | C20 C_other |
| ME | ILO section, J split by output | J58-J60 J61 J62_J63 |
| MK | ILO section | A B D E F G H I K L M N O P Q R S T |
| MK | ILO section, C split by output | C20 C_other |
| MK | ILO section, J split by output | J58-J60 J61 J62_J63 |
| MX | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| NO | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| RS | ILO section | A B D E F G H I K L M N O P Q R S T |
| RS | ILO section, C split by output | C20 C_other |
| RS | ILO section, J split by output | J58-J60 J61 J62_J63 |
| RU | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| SA | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| TR | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| UK | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| US | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
| WRL_REST | ILO world less FIGARO countries | A B D E F G H I K L M N O P Q R S T |
| WRL_REST | ILO world less FIGARO countries, C split by output | C20 C_other |
| WRL_REST | ILO world less FIGARO countries, J split by output | J58-J60 J61 J62_J63 |
| ZA | OECD TiM | A B C20 C_other D E F G H I J58-J60 J61 J62_J63 K L M N O P Q R S T |
