# ============================================================================
# Builds data/eurostat_eu_assets.csv: the net capital stock by type of asset
# of the NACE sections and of the A64 industries J58-J60, J61, J62_J63 and
# C20, for the countries and years of data/eurostat_eu_sectors.csv, so that
# the Sraffian benchmark (`capital_by_producer`, `sraffian_transfers`,
# src/value_transfers.jl) runs offline.
#
#     julia --project=. data/build_eurostat_assets.jl [output folder]
#
# Needs network. Every value is optional: a stock Eurostat doesn't publish is
# left empty. Writes eurostat_eu_assets.csv and eurostat_eu_assets_PROVENANCE.md
# next to this file, or into the folder given as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
using Printf

const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]
const SECTORS = CSV.read(joinpath(@__DIR__, "eurostat_eu_sectors.csv"), DataFrame)
const COUNTRIES = sort(unique(String.(SECTORS.geo)))
const GEO = join(COUNTRIES, "+")
const INDUSTRIES = ["J58-J60", "J61", "J62_J63", "C20"]

# column => (asset code, description); net stocks at current replacement cost
const ASSETS = [
    "total"        => ("N11N",   "all fixed assets"),
    "construction" => ("N11KN",  "dwellings and other buildings and structures"),
    "machinery"    => ("N11MN",  "machinery and equipment and weapons systems (transport, ICT, other)"),
    "cultivated"   => ("N115N",  "cultivated biological resources"),
    "IPP"          => ("N117N",  "intellectual property products"),
    "RD"           => ("N1171N", "research and development"),
    "software"     => ("N1173N", "computer software and databases"),
]

function main()
    data = Dict{String, Any}()
    for (col, (code, _)) in ASSETS
        key = "A.CRC_MEUR..$code.$GEO"
        sec = _fetch_eurostat_sections_by_geo("NAMA_10_NFA_ST", key; readtimeout = 900)
        ind = _fetch_eurostat_sections_by_geo("NAMA_10_NFA_ST", key; readtimeout = 900, codes = INDUSTRIES)
        data[col] = (sec, ind)
        @info "fetched" col
    end
    value(col, g, c, y) = (d = c in INDUSTRIES ? data[col][2] : data[col][1];
                           get(get(get(d, g, Dict()), c, Dict()), y, nothing))
    cols = first.(ASSETS)
    rows = Vector{Vector{String}}()
    filled = Dict(c => 0 for c in cols)
    for g in COUNTRIES, c in vcat(NACE_SECTIONS, INDUSTRIES)
        for y in sort(unique(SECTORS.year[SECTORS.geo .== g]))
            vals = [value(col, g, c, y) for col in cols]
            all(isnothing, vals) && continue
            for (k, v) in zip(cols, vals)
                v === nothing || (filled[k] += 1)
            end
            push!(rows, vcat(g, c, string(y), [v === nothing ? "" : @sprintf("%.6g", v) for v in vals]))
        end
    end
    csv = joinpath(OUT_DIR, "eurostat_eu_assets.csv")
    open(csv, "w") do io
        println(io, join(vcat("geo", "industry", "year", cols), ","))
        foreach(r -> println(io, join(r, ",")), rows)
    end
    n = length(rows)
    prov = joinpath(OUT_DIR, "eurostat_eu_assets_PROVENANCE.md")
    open(prov, "w") do io
        print(io, """
        # Net capital stock by asset: provenance

        > Source: Eurostat, `NAMA_10_NFA_ST` (cross-classification of fixed
        > assets by industry and by asset, stocks), net stocks at current
        > replacement cost, million euros, end of year, extracted
        > $(Dates.today()) from the SDMX dissemination API.

        Eurostat data are reusable under the Commission's reuse policy
        (Decision 2011/833/EU) and licensed CC BY 4.0: credit the source and
        indicate changes. The changes made here are listed below.

        `eurostat_eu_assets.csv` holds, for the countries and years of
        `eurostat_eu_sectors.csv`, the net capital stock of each NACE
        section and of the A64 industries $(join(INDUSTRIES, ", ")) (`industry`)
        by type of asset, for the Sraffian benchmark of the value-transfer
        test: `capital_by_producer` (`src/value_transfers.jl`) maps each
        asset to the industry that produces it to build a capital matrix.
        A stock Eurostat doesn't publish is left empty, and a row with no
        value at all is dropped. Built by `data/build_eurostat_assets.jl`.
        Values are stored to six significant figures.

        | column | asset | content | values |
        |---|---|---|---|
        """)
        for (col, (code, desc)) in ASSETS
            println(io, "| `$col` | `$code` | $desc | $(filled[col]) of $n |")
        end
    end
    @info "wrote" csv prov rows = n
end

main()
