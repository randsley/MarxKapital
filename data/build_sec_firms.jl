# ============================================================================
# Builds data/sec_firms.csv and data/sec_firm_names.csv: a panel of US-listed firms' accounts from the
# SEC's XBRL financial data (US GAAP), fiscal years 2009–2024, for the
# firm-level techno-feudalism test (profit rates, rents over the average rate,
# their persistence, and investment, of the platform firms against the rest).
#
#     SEC_CONTACT="Name email" julia --project=. data/build_sec_firms.jl [output folder]
#
# The SEC's fair-access policy asks every automated client to name a contact
# in its User-Agent and to send at most 10 requests a second; the builder
# reads the contact from the environment variable SEC_CONTACT (set it
# yourself, it is never written anywhere) and stops if it is not set.
#
# Sources (data.sec.gov, public domain):
#   - the XBRL "frames" API: one US GAAP tag for every filer in one calendar
#     year (`CY2019` for flows, the annual period closest to the calendar
#     year; `CY2019Q4I` for stocks, the balance sheet closest to its end);
#   - the "submissions" API, one request per firm kept: name, ticker, SIC
#     code and fiscal-year end.
# Raw JSON is cached in ~/.cache/marxkapital/sec (SEC_CACHE to move it), so a
# rebuild makes no requests. Needs JSON.jl (`julia install_deps.jl
# --notebook-test`). Writes the CSV and sec_firms_PROVENANCE.md next to this
# file, or into the folder given as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
using JSON, Printf

const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]
const YEARS = 2009:2024
const CACHE = get(ENV, "SEC_CACHE", joinpath(homedir(), ".cache", "marxkapital", "sec"))
const MIN_ASSETS = 10e6        # firms kept: total assets of at least $10m in some year
# predecessor => successor, for firms that changed CIK in a reorganisation: the successor takes the
# predecessor's years it does not report itself (Google Inc. became Alphabet Inc. in 2015)
const PREDECESSORS = Dict(1288776 => 1652044)

# variable => (instant?, tags in order of preference; the first a firm reports in a year wins)
const VARIABLES = [
    :revenue      => (false, ["Revenues", "RevenueFromContractWithCustomerExcludingAssessedTax", "SalesRevenueNet",
                              "RevenueFromContractWithCustomerIncludingAssessedTax"]),
    :op_income    => (false, ["OperatingIncomeLoss"]),
    :pretax       => (false, ["IncomeLossFromContinuingOperationsBeforeIncomeTaxesExtraordinaryItemsNoncontrollingInterest",
                              "IncomeLossFromContinuingOperationsBeforeIncomeTaxesMinorityInterestAndIncomeLossFromEquityMethodInvestments",
                              "IncomeLossFromContinuingOperationsBeforeIncomeTaxesDomestic"]),
    :interest     => (false, ["InterestExpense", "InterestExpenseNonoperating", "InterestExpenseDebt", "InterestPaidNet"]),
    :da           => (false, ["DepreciationDepletionAndAmortization", "DepreciationAmortizationAndAccretionNet",
                              "DepreciationAndAmortization", "Depreciation"]),
    :rd           => (false, ["ResearchAndDevelopmentExpense", "ResearchAndDevelopmentExpenseExcludingAcquiredInProcessCost"]),
    :capex        => (false, ["PaymentsToAcquirePropertyPlantAndEquipment", "PaymentsToAcquireProductiveAssets"]),
    :ppe          => (true,  ["PropertyPlantAndEquipmentNet"]),
    :assets       => (true,  ["Assets"]),
    :cash         => (true,  ["CashAndCashEquivalentsAtCarryingValue", "CashCashEquivalentsRestrictedCashAndRestrictedCashEquivalents"]),
    :securities_st => (true, ["ShortTermInvestments", "MarketableSecuritiesCurrent", "AvailableForSaleSecuritiesDebtSecuritiesCurrent"]),
    :securities_lt => (true, ["MarketableSecuritiesNoncurrent", "LongTermInvestments", "AvailableForSaleSecuritiesDebtSecuritiesNoncurrent"]),
    :goodwill     => (true,  ["Goodwill"]),
    :intangibles  => (true,  ["IntangibleAssetsNetExcludingGoodwill", "FiniteLivedIntangibleAssetsNet"]),
]

function contact()
    c = strip(get(ENV, "SEC_CONTACT", ""))
    isempty(c) && error("""set SEC_CONTACT to a name and email for the SEC's User-Agent (its fair-access
                           policy), e.g. export SEC_CONTACT="Project Name you@example.org" """)
    return "MarxKapital " * c
end

const LAST = Ref(0.0)
"""GET a data.sec.gov path, cached; at most ~8 requests a second. `nothing` on 404."""
function sec_json(path)
    file = joinpath(CACHE, replace(path, "/" => "_"))
    if !isfile(file)
        mkpath(CACHE)
        wait = 0.125 - (time() - LAST[])
        wait > 0 && sleep(wait)
        LAST[] = time()
        resp = HTTP.get("https://data.sec.gov/$path", ["User-Agent" => contact(), "Accept-Encoding" => "gzip, deflate"];
                        status_exception = false, readtimeout = 300, retry = true, retries = 3)
        resp.status == 404 && (write(file, "null"); return nothing)
        resp.status == 200 || error("SEC $(resp.status) for $path")
        write(file, resp.body)
    end
    return JSON.parsefile(file)
end

"""One tag for every filer in a year: Dict cik => value (USD)."""
function frame(tag, year, instant)
    d = sec_json("api/xbrl/frames/us-gaap/$tag/USD/CY$(year)$(instant ? "Q4I" : "").json")
    d === nothing && return Dict{Int, Float64}()
    return Dict(Int(r["cik"]) => Float64(r["val"]) for r in d["data"])
end

function main()
    contact()                                   # fail early without a contact
    mkpath(OUT_DIR)
    names_seen = Dict{Int, String}()
    vals = Dict{Tuple{Symbol, Int, Int}, Float64}()     # (variable, cik, year) => value
    used = Dict{Tuple{Symbol, String}, Int}()            # (variable, tag) => observations
    for (v, (instant, tags)) in VARIABLES, y in YEARS
        for tag in tags
            for (cik, x) in frame(tag, y, instant)
                haskey(vals, (v, cik, y)) && continue
                vals[(v, cik, y)] = x
                used[(v, tag)] = get(used, (v, tag), 0) + 1
            end
        end
        @info "frames" v y
    end
    for (old, new) in PREDECESSORS, k in collect(keys(vals))
        k[2] == old || continue
        get!(vals, (k[1], new, k[3]), vals[k])
        delete!(vals, k)
    end
    ciks = sort(unique(k[2] for k in keys(vals) if k[1] == :assets && vals[k] >= MIN_ASSETS))
    @info "firms with assets ≥ \$$(round(Int, MIN_ASSETS / 1e6))m in some year" n = length(ciks)
    meta = Dict{Int, NamedTuple}()
    for (k, cik) in enumerate(ciks)
        s = sec_json(@sprintf("submissions/CIK%010d.json", cik))
        s === nothing && continue
        sic = something(tryparse(Int, string(get(s, "sic", ""))), -1)
        tick = get(s, "tickers", Any[])
        meta[cik] = (name = string(get(s, "name", "")), ticker = isempty(tick) ? "" : string(first(tick)), sic = sic,
                     fye = string(something(get(s, "fiscalYearEnd", ""), "")))
        k % 500 == 0 && @info "submissions" k
    end
    vars = first.(VARIABLES)
    f6(x) = x === missing ? "" : @sprintf("%.6g", x / 1e6)
    csv = joinpath(OUT_DIR, "sec_firms.csv")
    n = 0
    open(csv, "w") do io
        println(io, join(vcat(["cik", "sic", "year"], string.(vars)), ","))
        for cik in ciks, y in YEARS
            haskey(meta, cik) || continue
            row = [get(vals, (v, cik, y), missing) for v in vars]
            row[findfirst(==(:assets), vars)] === missing && continue
            all(row[findfirst(==(v), vars)] === missing for v in (:op_income, :pretax)) && continue
            m = meta[cik]
            println(io, join(vcat([string(cik), string(m.sic), string(y)], f6.(row)), ","))
            n += 1
        end
    end
    open(joinpath(OUT_DIR, "sec_firm_names.csv"), "w") do io
        println(io, "cik,name,ticker,sic,fye")
        for cik in ciks
            haskey(meta, cik) || continue
            m = meta[cik]
            println(io, join([string(cik), "\"" * replace(m.name, "\"" => "'") * "\"", m.ticker, string(m.sic), m.fye], ","))
        end
    end
    open(joinpath(OUT_DIR, "sec_firms_PROVENANCE.md"), "w") do io
        println(io, """
        # US-listed firms' accounts: provenance

        > Source: U.S. Securities and Exchange Commission, XBRL financial data
        > (US GAAP), `frames` API, calendar years $(first(YEARS))–$(last(YEARS)), and the
        > `submissions` API for each firm's name, ticker, SIC code and fiscal-year end.
        > Extracted $(Dates.today()) by `data/build_sec_firms.jl`.

        Google Inc. (CIK 1288776) is joined to Alphabet Inc. (1652044) for the years
        before Alphabet reports. Tags a firm defines itself are not in the SEC's
        frames: Alphabet's depreciation 2015–2022 and Amazon's technology and
        content expense (its R&D) are missing.

        `sec_firm_names.csv` gives each firm's name, first ticker, SIC code and
        fiscal-year end (`MMDD`) as the SEC lists them now.
        `sec_firms.csv` has one row per firm (`cik`) and calendar year with total
        assets and either operating income or pre-tax income, for the $(length(meta)) firms with total assets of at
        least \$$(round(Int, MIN_ASSETS / 1e6)) million in some year ($n rows). Values are millions of
        US dollars, to six significant figures. A flow is the annual period the SEC
        aligns to the calendar year (`CY2019`: the fiscal year closest to it), a
        stock the balance sheet closest to its end (`CY2019Q4I`). Each variable takes
        the first tag in this list that the firm reports in that year:

        | variable | tag | observations |
        |---|---|---|""")
        for (v, (_, tags)) in VARIABLES, tag in tags
            println(io, "| $v | `$tag` | $(get(used, (v, tag), 0)) |")
        end
    end
    @info "written" csv rows = n firms = length(meta)
end

main()
