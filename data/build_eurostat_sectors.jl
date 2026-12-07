# ============================================================================
# Builds data/eurostat_eu_sectors.csv: a static Eurostat extract of the
# annual sectoral accounts of the EU countries (19 NACE sections, every year
# published), so that notebooks 9–12 (notebooks/jupyter/09_… to 12_…) run
# offline. Uses the package's own Eurostat parser
# (`_fetch_eurostat_sections_by_geo`, src/eurostat_sdmx.jl), so the dataflows,
# keys and units are the ones the calibration uses.
#
#     julia --project=. data/build_eurostat_sectors.jl
#
# Needs network. Writes eurostat_eu_sectors.csv and
# eurostat_eu_sectors_PROVENANCE.md next to this file, or into the folder
# given as the first argument (to compare a rebuild with the committed file). A country is kept
# only if every series is published for every section over a run of
# consecutive years; otherwise it is dropped with a warning, and the
# provenance file records why. The volume and hours series (OPTIONAL) are
# optional: they don't decide which countries and years are kept, and a value
# Eurostat doesn't publish is left empty.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
using Printf

# EU27 except Malta, which publishes no capital stock for sections B and D
const COUNTRIES = ["AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HR",
                   "HU", "IE", "IT", "LT", "LU", "LV", "NL", "PL", "PT", "RO", "SE", "SI", "SK"]
const GEO = join(COUNTRIES, "+")

# column => (dataflow, key, description)
const SERIES = [
    "GVA"           => ("NAMA_10_A64",    "A.CP_MEUR..B1G.$GEO",       "gross value added, current prices, million euros"),
    "compensation"  => ("NAMA_10_A64",    "A.CP_MEUR..D1.$GEO",        "compensation of employees, current prices, million euros"),
    "CFC"           => ("NAMA_10_A64",    "A.CP_MEUR..P51C.$GEO",      "consumption of fixed capital, current prices, million euros"),
    "GFCF"          => ("NAMA_10_A64_P5", "A.CP_MEUR..N11G.P51G.$GEO", "gross fixed capital formation, all fixed assets, current prices, million euros"),
    "capital_stock" => ("NAMA_10_NFA_ST", "A.CRC_MEUR..N11N.$GEO",     "net fixed capital stock, current replacement cost, million euros (end of year)"),
    "employment"    => ("NAMA_10_A64_E",  "A.THS_PER..EMP_DC.$GEO",    "total employment, domestic concept, thousand persons"),
    "employees"     => ("NAMA_10_A64_E",  "A.THS_PER..SAL_DC.$GEO",    "employees, domestic concept, thousand persons"),
]

# Optional columns: chain-linked volumes, for real flows (notebook 12), and
# hours worked, for the value-transfer decomposition.
const OPTIONAL = [
    "GVA_volume"      => ("NAMA_10_A64",    "A.CLV15_MEUR..B1G.$GEO",       "gross value added, chain-linked volumes (2015), million euros"),
    "GFCF_volume"     => ("NAMA_10_A64_P5", "A.CLV15_MEUR..N11G.P51G.$GEO", "gross fixed capital formation, all fixed assets, chain-linked volumes (2015), million euros"),
    "hours"           => ("NAMA_10_A64_E",  "A.THS_HW..EMP_DC.$GEO",        "hours worked by total employment, domestic concept, thousand hours"),
    "hours_employees" => ("NAMA_10_A64_E",  "A.THS_HW..SAL_DC.$GEO",        "hours worked by employees, domestic concept, thousand hours"),
    "capital_IPP"     => ("NAMA_10_NFA_ST", "A.CRC_MEUR..N117N.$GEO",       "net capital stock of intellectual property products, current replacement cost, million euros (end of year)"),
    "capital_pyr"     => ("NAMA_10_NFA_ST", "A.PYR_MEUR..N11N.$GEO",        "net fixed capital stock at the previous year's prices, million euros (end of year)"),
    "capital_IPP_pyr" => ("NAMA_10_NFA_ST", "A.PYR_MEUR..N117N.$GEO",       "net capital stock of intellectual property products at the previous year's prices, million euros (end of year)"),
    "GFCF_IPP"        => ("NAMA_10_A64_P5", "A.CP_MEUR..N117G.P51G.$GEO",   "gross fixed capital formation in intellectual property products, current prices, million euros"),
]

const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]

"""Years in which every series is published for every section of `geo`, or a reason it is dropped."""
function country_years(data, geo)
    for (col, _) in SERIES
        d = get(data[col], geo, nothing)
        d === nothing && return "no $col"
        miss = setdiff(NACE_SECTIONS, keys(d))
        isempty(miss) || return "no $col for sections $(join(miss, ","))"
    end
    years = sort(collect(reduce(intersect, (Set(keys(data[col][geo][s])) for (col, _) in SERIES
                                                                          for s in NACE_SECTIONS))))
    isempty(years) && return "no year with every series for every section"
    gaps = [y for y in first(years):last(years) if !(y in years)]
    isempty(gaps) || return "years missing inside the range: $(join(gaps, ","))"
    return years
end

function main()
    data = Dict{String, Dict{String, Dict{String, Dict{Int, Float64}}}}()
    for (col, (flow, key, _)) in vcat(SERIES, OPTIONAL)
        d = _fetch_eurostat_sections_by_geo(flow, key; readtimeout = 600)
        isempty(d) && error("$col ($flow): no data returned")
        data[col] = d
        @info "fetched" col countries = length(d)
    end

    kept, dropped = Pair{String, Vector{Int}}[], Pair{String, String}[]
    for geo in COUNTRIES
        ys = country_years(data, geo)
        if ys isa String
            @warn "dropping $geo: $ys"
            push!(dropped, geo => ys)
        else
            push!(kept, geo => ys)
        end
    end
    isempty(kept) && error("no country with complete data")

    csv = joinpath(OUT_DIR, "eurostat_eu_sectors.csv")
    cols, vcols = first.(SERIES), first.(OPTIONAL)
    names_by_code = Dict(PT_SECTORS)
    nmissing = Dict(c => 0 for c in vcols)
    optional(c, geo, s, y) = begin
        v = get(get(get(data[c], geo, Dict()), s, Dict()), y, nothing)
        v === nothing && (nmissing[c] += 1)
        v === nothing ? "" : @sprintf("%.6g", v)
    end
    open(csv, "w") do io
        println(io, join(vcat("geo", "section", "sector", "year", cols, vcols), ","))
        for (geo, years) in kept, s in NACE_SECTIONS, y in years
            vals = [@sprintf("%.6g", data[c][geo][s][y]) for c in cols]
            vvals = [optional(c, geo, s, y) for c in vcols]
            println(io, join(vcat(geo, s, "\"$(names_by_code[s])\"", string(y), vals, vvals), ","))
        end
    end

    prov = joinpath(OUT_DIR, "eurostat_eu_sectors_PROVENANCE.md")
    open(prov, "w") do io
        print(io, """
        # Eurostat sectoral accounts of the EU countries: provenance

        > Source: Eurostat, national accounts (ESA 2010) by industry, extracted
        > $(Dates.today()) from the SDMX dissemination API.

        Eurostat data are reusable under the Commission's reuse policy
        (Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
        indicate changes. The changes made here are listed below.

        `eurostat_eu_sectors.csv` holds the 19 NACE Rev. 2 sections A–S of
        $(length(kept)) EU countries, one row per country (`geo`, Eurostat code),
        section and year. For each country it keeps the years in which every
        series below is published for every section; the panel is therefore
        balanced within a country and unbalanced across countries. Malta is
        left out (no capital stock for sections B and D). It is built by
        `data/build_eurostat_sectors.jl` with the package's own parser
        (`_fetch_eurostat_sections_by_geo`, `src/eurostat_sdmx.jl`), so the
        dataflows and keys are the ones `calibrate_portugal_model(...;
        data_source = :eurostat)` uses. Values are stored to six significant
        figures. Read it with `CSV.read` (see notebooks 9–12).

        **Prices.** Flows are at current prices and the capital stock at
        current replacement cost, so ratios such as the rate of profit compare
        like with like (the `:current_cost` valuation of the AMECO time
        series). Recent years are provisional and may be revised.

        **Volumes.** `GVA_volume` and `GFCF_volume` are chain-linked volumes
        (reference year 2015), used for real flows (notebook 12): the sector's
        GVA deflator is `GVA/GVA_volume`. Chain-linked volumes are not additive
        across sections, so use them only in ratios within a section. They are
        optional columns: they don't decide which countries and years are
        kept, and a value Eurostat doesn't publish is left empty.

        **Hours.** `hours` and `hours_employees` are hours worked by everyone
        employed and by employees only, for the value-transfer decomposition
        (direct labour time by sector, and imputing a wage to the
        self-employed per hour). They are optional columns like the volumes.

        **Intellectual property and net investment.** `capital_IPP` is the
        part of `capital_stock` in intellectual property products (R&D,
        software and databases, other IPP), so `capital_stock − capital_IPP`
        is tangible capital; `GFCF_IPP` is the part of `GFCF`. `capital_pyr`
        and `capital_IPP_pyr` are the same stocks at the end of the year at
        the previous year's prices: `capital_pyr` of year t minus
        `capital_stock` of year t−1 is net investment in volume, at the
        prices of t−1 (with any other change in volume). Optional columns.

        | country | years |
        |---|---|
        """)
        for (geo, years) in kept
            println(io, "| $geo | $(first(years))–$(last(years)) |")
        end
        if !isempty(dropped)
            println(io, "\nDropped:\n")
            for (geo, why) in dropped
                println(io, "- $geo: $why")
            end
        end
        print(io, """

        | column | dataflow | key | content |
        |---|---|---|---|
        """)
        for (col, (flow, key, desc)) in vcat(SERIES, OPTIONAL)
            println(io, "| `$col` | `$flow` | `$(replace(key, GEO => "<geo>"))` | $desc |")
        end
        println(io, "\nEmpty optional cells: ",
                join(("`$c` $(nmissing[c])" for c in vcols), ", "), ".")
    end
    @info "wrote" csv prov countries = length(kept) dropped = first.(dropped)
end

main()
