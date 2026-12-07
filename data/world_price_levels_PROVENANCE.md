# Price levels of FIGARO's world areas: provenance

> Source: World Bank, World Development Indicators, GDP in current US dollars
> (`NY.GDP.MKTP.CD`) and at purchasing-power parities in current international
> dollars (`NY.GDP.MKTP.PP.CD`), 2010–2022. Extracted 2026-12-07 from the
> World Bank API by `data/build_world_price_levels.jl`.

`price_level` = `gdp_usd / gdp_ppp` (the United States = 1). `WRL_REST` is the
world (`WLD`) less the 49 FIGARO countries, at market rates over the same at PPP.
