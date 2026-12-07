# ============================================================================
# Builds data/eurostat_eu_a64.csv: the A64 industries inside NACE sections J
# and C that the value-transfer test needs (J58-J60 publishing and
# broadcasting, J61 telecommunications, J62_J63 IT and information services,
# C20 chemicals), for the countries and years of data/eurostat_eu_sectors.csv,
# so that notebook 16 runs offline. The sections themselves stay in that
# extract; `split_sections` (src/value_transfers.jl) puts the two together.
#
#     julia --project=. data/build_eurostat_a64.jl [output folder]
#
# Needs network, data/eurostat_eu_sectors.csv and data/euklems_capital_shares.csv
# (data/build_euklems_shares.jl). Every series is optional: a value Eurostat
# doesn't publish is left empty. Where Eurostat publishes no capital stock for
# an industry but EUKLEMS gives its share of the section (Germany, Spain,
# Denmark, to 2021), the stock is that share of Eurostat's own section stock,
# and `capital_source` says which. Writes eurostat_eu_a64.csv and
# eurostat_eu_a64_PROVENANCE.md next to this file, or into the folder given
# as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
using Printf

const INDUSTRIES = ["J58-J60" => "J", "J61" => "J", "J62_J63" => "J", "C20" => "C"]
const CODES = first.(INDUSTRIES)
const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]

const SECTORS = CSV.read(joinpath(@__DIR__, "eurostat_eu_sectors.csv"), DataFrame)
const COUNTRIES = sort(unique(String.(SECTORS.geo)))
const GEO = join(COUNTRIES, "+")

# column => (dataflow, key, description); the keys of the section extract
const SERIES = [
    "GVA"             => ("NAMA_10_A64",    "A.CP_MEUR..B1G.$GEO",       "gross value added, current prices, million euros"),
    "compensation"    => ("NAMA_10_A64",    "A.CP_MEUR..D1.$GEO",        "compensation of employees, current prices, million euros"),
    "CFC"             => ("NAMA_10_A64",    "A.CP_MEUR..P51C.$GEO",      "consumption of fixed capital, current prices, million euros"),
    "GFCF"            => ("NAMA_10_A64_P5", "A.CP_MEUR..N11G.P51G.$GEO", "gross fixed capital formation, all fixed assets, current prices, million euros"),
    "capital_stock"   => ("NAMA_10_NFA_ST", "A.CRC_MEUR..N11N.$GEO",     "net fixed capital stock, current replacement cost, million euros (end of year)"),
    "capital_IPP"     => ("NAMA_10_NFA_ST", "A.CRC_MEUR..N117N.$GEO",    "net capital stock of intellectual property products, current replacement cost, million euros (end of year)"),
    "capital_pyr"     => ("NAMA_10_NFA_ST", "A.PYR_MEUR..N11N.$GEO",     "net fixed capital stock at the previous year's prices, million euros (end of year)"),
    "capital_IPP_pyr" => ("NAMA_10_NFA_ST", "A.PYR_MEUR..N117N.$GEO",    "net capital stock of intellectual property products at the previous year's prices, million euros (end of year)"),
    "GFCF_IPP"        => ("NAMA_10_A64_P5", "A.CP_MEUR..N117G.P51G.$GEO", "gross fixed capital formation in intellectual property products, current prices, million euros"),
    "employment"      => ("NAMA_10_A64_E",  "A.THS_PER..EMP_DC.$GEO",    "total employment, domestic concept, thousand persons"),
    "employees"       => ("NAMA_10_A64_E",  "A.THS_PER..SAL_DC.$GEO",    "employees, domestic concept, thousand persons"),
    "hours"           => ("NAMA_10_A64_E",  "A.THS_HW..EMP_DC.$GEO",     "hours worked by total employment, domestic concept, thousand hours"),
    "hours_employees" => ("NAMA_10_A64_E",  "A.THS_HW..SAL_DC.$GEO",     "hours worked by employees, domestic concept, thousand hours"),
]

function main()
    data = Dict{String, Dict{String, Dict{String, Dict{Int, Float64}}}}()
    for (col, (flow, key, _)) in SERIES
        d = _fetch_eurostat_sections_by_geo(flow, key; readtimeout = 900, codes = CODES)
        isempty(d) && error("$col ($flow): no data returned")
        data[col] = d
        @info "fetched" col countries = length(d)
    end
    shares = CSV.read(joinpath(@__DIR__, "euklems_capital_shares.csv"), DataFrame)
    share = Dict((String(r.geo), String(r.industry), Int(r.year)) => Float64(r.share) for r in eachrow(shares))
    share_IPP = Dict((String(r.geo), String(r.industry), Int(r.year)) => Float64(r.share_IPP)
                     for r in eachrow(shares) if !ismissing(r.share_IPP))
    sec = Dict((String(r.geo), String(r.section), Int(r.year)) => r for r in eachrow(SECTORS))
    value(col, g, ind, y) = get(get(get(data[col], g, Dict()), ind, Dict()), y, nothing)

    cols = first.(SERIES)
    rows = Vector{Vector{String}}()
    nfilled = Dict(c => 0 for c in cols); nklems = 0
    for g in COUNTRIES, (ind, parent) in INDUSTRIES
        for y in sort(unique(SECTORS.year[SECTORS.geo .== g]))
            vals = String[]
            source = ""
            for c in cols
                v = value(c, g, ind, y)
                if c == "capital_stock"
                    if v !== nothing
                        source = "eurostat"
                    elseif haskey(share, (g, ind, y))
                        v = share[(g, ind, y)] * sec[(g, parent, y)].capital_stock
                        source = "euklems_share"; nklems += 1
                    end
                elseif c == "capital_IPP" && v === nothing && source == "euklems_share" &&
                       haskey(share_IPP, (g, ind, y)) && !ismissing(sec[(g, parent, y)].capital_IPP)
                    v = share_IPP[(g, ind, y)] * sec[(g, parent, y)].capital_IPP
                end
                v === nothing || (nfilled[c] += 1)
                push!(vals, v === nothing ? "" : @sprintf("%.6g", v))
            end
            push!(rows, vcat(g, ind, parent, string(y), vals, source))
        end
    end

    # check: the J industries' flows add up to the section's where all are published
    dev = 0.0
    for g in COUNTRIES, y in sort(unique(SECTORS.year[SECTORS.geo .== g]))
        parts = [value("GVA", g, i, y) for i in ("J58-J60", "J61", "J62_J63")]
        any(isnothing, parts) && continue
        dev = max(dev, abs(sum(parts) - sec[(g, "J", y)].GVA) / abs(sec[(g, "J", y)].GVA))
    end

    csv = joinpath(OUT_DIR, "eurostat_eu_a64.csv")
    open(csv, "w") do io
        println(io, join(vcat("geo", "industry", "section", "year", cols, "capital_source"), ","))
        foreach(r -> println(io, join(r, ",")), rows)
    end
    prov = joinpath(OUT_DIR, "eurostat_eu_a64_PROVENANCE.md")
    n = length(rows)
    open(prov, "w") do io
        print(io, """
        # Eurostat A64 industries inside sections J and C: provenance

        > Source: Eurostat, national accounts (ESA 2010) by industry, extracted
        > $(Dates.today()) from the SDMX dissemination API; capital-stock
        > shares for Germany, Spain and Denmark from EUKLEMS & INTANProd
        > (see `euklems_capital_shares_PROVENANCE.md`).

        Eurostat data are reusable under the Commission's reuse policy
        (Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
        indicate changes. The changes made here are listed below.

        `eurostat_eu_a64.csv` holds four A64 industries, one row per country
        (`geo`), industry and year, for the $(length(COUNTRIES)) countries and the years of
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
        $(nklems) of the $(n) rows use a share. In those rows `capital_IPP`
        (intellectual property products) is likewise KLEMS's IPP share
        (`share_IPP`) times Eurostat's IPP stock of the section; the stocks
        at the previous year's prices (`capital_pyr`, `capital_IPP_pyr`)
        are Eurostat's only. `capital_pyr` of year t minus `capital_stock`
        of t−1 is net investment in volume at the prices of t−1, and
        `GFCF_IPP` is the part of `GFCF` in intellectual property.

        **Consistency.** Where all three J industries are published, their
        GVA adds up to section J's in the section extract within
        $(@sprintf("%.1e", dev)) (relative).

        | column | dataflow | key | content | values |
        |---|---|---|---|---|
        """)
        for (col, (flow, key, desc)) in SERIES
            println(io, "| `$col` | `$flow` | `$(replace(key, GEO => "<geo>"))` | $desc | $(nfilled[col]) of $n |")
        end
    end
    @info "wrote" csv prov rows = n euklems = nklems gva_dev = dev
end

main()
