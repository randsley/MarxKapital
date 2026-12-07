# US-listed firms' accounts: provenance

> Source: U.S. Securities and Exchange Commission, XBRL financial data
> (US GAAP), `frames` API, calendar years 2009–2024, and the
> `submissions` API for each firm's name, ticker, SIC code and fiscal-year end.
> Extracted 2026-12-07 by `data/build_sec_firms.jl`.

Google Inc. (CIK 1288776) is joined to Alphabet Inc. (1652044) for the years
before Alphabet reports. Tags a firm defines itself are not in the SEC's
frames: Alphabet's depreciation 2015–2022 and Amazon's technology and
content expense (its R&D) are missing.

`sec_firm_names.csv` gives each firm's name, first ticker, SIC code and
fiscal-year end (`MMDD`) as the SEC lists them now.
`sec_firms.csv` has one row per firm (`cik`) and calendar year with total
assets and either operating income or pre-tax income, for the 11598 firms with total assets of at
least $10 million in some year (83557 rows). Values are millions of
US dollars, to six significant figures. A flow is the annual period the SEC
aligns to the calendar year (`CY2019`: the fiscal year closest to it), a
stock the balance sheet closest to its end (`CY2019Q4I`). Each variable takes
the first tag in this list that the firm reports in that year:

| variable | tag | observations |
|---|---|---|
| revenue | `Revenues` | 50518 |
| revenue | `RevenueFromContractWithCustomerExcludingAssessedTax` | 17661 |
| revenue | `SalesRevenueNet` | 12512 |
| revenue | `RevenueFromContractWithCustomerIncludingAssessedTax` | 2877 |
| op_income | `OperatingIncomeLoss` | 86748 |
| pretax | `IncomeLossFromContinuingOperationsBeforeIncomeTaxesExtraordinaryItemsNoncontrollingInterest` | 58357 |
| pretax | `IncomeLossFromContinuingOperationsBeforeIncomeTaxesMinorityInterestAndIncomeLossFromEquityMethodInvestments` | 27280 |
| pretax | `IncomeLossFromContinuingOperationsBeforeIncomeTaxesDomestic` | 3273 |
| interest | `InterestExpense` | 68173 |
| interest | `InterestExpenseNonoperating` | 483 |
| interest | `InterestExpenseDebt` | 5272 |
| interest | `InterestPaidNet` | 12039 |
| da | `DepreciationDepletionAndAmortization` | 53599 |
| da | `DepreciationAmortizationAndAccretionNet` | 4936 |
| da | `DepreciationAndAmortization` | 18705 |
| da | `Depreciation` | 17768 |
| rd | `ResearchAndDevelopmentExpense` | 39012 |
| rd | `ResearchAndDevelopmentExpenseExcludingAcquiredInProcessCost` | 1349 |
| capex | `PaymentsToAcquirePropertyPlantAndEquipment` | 70818 |
| capex | `PaymentsToAcquireProductiveAssets` | 9188 |
| ppe | `PropertyPlantAndEquipmentNet` | 81413 |
| assets | `Assets` | 105455 |
| cash | `CashAndCashEquivalentsAtCarryingValue` | 104291 |
| cash | `CashCashEquivalentsRestrictedCashAndRestrictedCashEquivalents` | 7520 |
| securities_st | `ShortTermInvestments` | 10361 |
| securities_st | `MarketableSecuritiesCurrent` | 4925 |
| securities_st | `AvailableForSaleSecuritiesDebtSecuritiesCurrent` | 2784 |
| securities_lt | `MarketableSecuritiesNoncurrent` | 2378 |
| securities_lt | `LongTermInvestments` | 6054 |
| securities_lt | `AvailableForSaleSecuritiesDebtSecuritiesNoncurrent` | 1134 |
| goodwill | `Goodwill` | 50885 |
| intangibles | `IntangibleAssetsNetExcludingGoodwill` | 38114 |
| intangibles | `FiniteLivedIntangibleAssetsNet` | 16845 |
