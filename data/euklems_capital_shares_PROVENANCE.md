# Capital-stock shares from EUKLEMS & INTANProd: provenance

> Source: EUKLEMS & INTANProd, 2025 release, Luiss Lab of European
> Economics (https://euklems-intanprod-llee.luiss.it/), capital
> accounts, downloaded 2026-12-06. Methodology: Bontadini, F.,
> Corrado, C., Haskel, J., Iommi, M. and Jona-Lasinio, C. (2023),
> *EUKLEMS & INTANProd: industry productivity accounts with
> intangibles. Sources of growth and productivity trends: methods and
> main measurement challenges*, Luiss Lab of European Economics.

The database asks to be cited whenever it is used; no other licence
is stated. Only derived shares are kept here, not the source data.

`euklems_capital_shares.csv` holds, for Germany, Spain and Denmark,
the share of the net capital stock of NACE section J (current
replacement cost, `K_GFCF`) held by each of its industries J58-J60
(publishing, audiovisual and broadcasting), J61
(telecommunications) and J62_J63 (IT and information services), and
the share of section C held by C20 (chemicals), where KLEMS
publishes them. `share_IPP` is the same share for the stock of
intellectual property products alone (ESA N117: KLEMS's `K_RD +
K_Soft_DB + K_OIPP`), empty where KLEMS doesn't publish it. Eurostat (`NAMA_10_NFA_ST`) publishes the capital
stock of section J for these countries but not its split.
`data/build_eurostat_a64.jl` multiplies the shares by Eurostat's own
stock of the section, so capital levels in the A64 extract are
always Eurostat's. Industry codes are Eurostat's (`J62_J63`, not
KLEMS's `J62-J63`). Built by `data/build_euklems_shares.jl`.

Where Eurostat publishes the split itself, KLEMS's shares reproduce
it exactly in France, Belgium and Czechia and within about two
points in the Netherlands, Portugal, Finland and Greece, but not in
Sweden, Austria or Italy; Eurostat's own split is used there.

| country | industry | years |
|---|---|---|
| DE | C20 | 1995–2021 |
| DE | J58-J60 | 1995–2021 |
| DE | J61 | 1995–2021 |
| DE | J62_J63 | 1995–2021 |
| DK | C20 | 1995–2021 |
| DK | J58-J60 | 1995–2021 |
| DK | J61 | 1995–2021 |
| DK | J62_J63 | 1995–2021 |
| ES | J58-J60 | 1995–2021 |
| ES | J61 | 1995–2021 |
| ES | J62_J63 | 1995–2021 |
