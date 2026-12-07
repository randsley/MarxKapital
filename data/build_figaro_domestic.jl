# ============================================================================
# Builds data/figaro_domestic.csv: the domestic block of Eurostat's FIGARO
# inter-country input-output tables (industry by industry, basic prices),
# aggregated to the industries of the value-transfer test, for the countries
# of data/eurostat_eu_sectors.csv and every year published (from 2010), so
# that the vertically integrated variant (`vertically_integrate`,
# src/value_transfers.jl) runs offline.
#
#     julia --project=. data/build_figaro_domestic.jl [output folder]
#
# Needs network (one request per country and FIGARO dataflow, about 10 s
# each). Writes figaro_domestic.csv and figaro_domestic_PROVENANCE.md next to
# this file, or into the folder given as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
using Printf

const FLOWS = ["NAIO_10_FCP_II1", "NAIO_10_FCP_II2", "NAIO_10_FCP_II3", "NAIO_10_FCP_II4"]
const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]
const SECTORS = CSV.read(joinpath(@__DIR__, "eurostat_eu_sectors.csv"), DataFrame)
const COUNTRIES = get(ENV, "FIGARO_COUNTRIES", "") == "" ? sort(unique(String.(SECTORS.geo))) :
                  split(ENV["FIGARO_COUNTRIES"], ",")

# the groups of the test: NACE sections, with J split into its three A64
# industries and C into C20 and the rest; T and U have no rows in the extracts
const GROUPS = vcat(["A", "B", "C20", "C_other", "D", "E", "F", "G", "H", "I", "J58-J60", "J61", "J62_J63"],
                    ["K", "L", "M", "N", "O", "P", "Q", "R", "S", "T"])
"""The group of a FIGARO industry code (e.g. `C10-12` → `C_other`, `J62_63` → `J62_J63`), or `nothing`."""
function group(code)
    (startswith(code, "P3") || startswith(code, "P5")) && return nothing   # final-demand columns
    code == "C20" && return "C20"
    startswith(code, "C") && return "C_other"
    code in ("J58", "J59_60") && return "J58-J60"
    code == "J61" && return "J61"
    code == "J62_63" && return "J62_J63"
    s = string(code[1])
    s == "U" && return nothing
    return s in GROUPS ? s : nothing
end
# value-added and tax rows of FIGARO (origin DOM)
const VA_ROWS = ["D1", "B2A3G", "D21X31", "D29X39", "OP_RES", "OP_NRES"]

function fetch_block(flow, geo)
    url = "$EUROSTAT_SDMX_BASE_URL/data/ESTAT,$flow,1.0/A...$geo.MIO_EUR.$geo+DOM?format=SDMX-CSV"
    resp = HTTP.get(url, ["Accept-Encoding" => "identity"]; readtimeout = 900, retry = true, retries = 3)
    return CSV.read(resp.body, DataFrame; types = Dict(:ind_use => String, :ind_ava => String, :c_orig => String))
end

function main()
    # gross output at basic prices (P1) from the national accounts: FIGARO's
    # column totals equal it, and the block downloaded has no import rows
    P1s = _fetch_eurostat_sections_by_geo("NAMA_10_A64", "A.CP_MEUR..P1.$(join(COUNTRIES, "+"))"; readtimeout = 600)
    P1i = _fetch_eurostat_sections_by_geo("NAMA_10_A64", "A.CP_MEUR..P1.$(join(COUNTRIES, "+"))"; readtimeout = 600,
                                          codes = ["J58-J60", "J61", "J62_J63", "C20"])
    function output(g, grp, y)
        sec(s) = get(get(get(P1s, g, Dict()), s, Dict()), y, missing)
        ind(i) = get(get(get(P1i, g, Dict()), i, Dict()), y, missing)
        grp == "C_other" && return sec("C") - ind("C20")
        grp in ("J58-J60", "J61", "J62_J63", "C20") && return ind(grp)
        return sec(grp)
    end

    rows = Vector{Vector{String}}()
    dev = DataFrame(geo = String[], year = Int[], group = String[], P1 = Float64[], inputs = Float64[])
    for g in COUNTRIES
        for flow in FLOWS
            d = try
                fetch_block(flow, g)
            catch err
                @warn "no FIGARO block" g flow err
                continue
            end
            nrow(d) == 0 && continue
            d.ug = [group(c) for c in d.ind_use]
            d = d[.!isnothing.(d.ug) .& .!ismissing.(d.OBS_VALUE), :]
            for y in sort(unique(d.TIME_PERIOD))
                dy = d[d.TIME_PERIOD .== y, :]
                Z = Dict((r, c) => 0.0 for r in vcat(GROUPS, VA_ROWS) for c in GROUPS)
                for r in eachrow(dy)
                    row = r.c_orig == "DOM" ? (r.ind_ava in VA_ROWS ? r.ind_ava : nothing) : group(r.ind_ava)
                    row === nothing && continue
                    Z[(row, r.ug)] += r.OBS_VALUE
                end
                x = [output(g, c, y) for c in GROUPS]
                for (rname, label) in vcat([(c, c) for c in GROUPS], [(v, v) for v in VA_ROWS])
                    push!(rows, vcat(g, string(y), label, [@sprintf("%.6g", Z[(rname, c)]) for c in GROUPS]))
                end
                push!(rows, vcat(g, string(y), "P1", [ismissing(v) ? "" : @sprintf("%.6g", v) for v in x]))
                for (j, c) in enumerate(GROUPS)
                    ismissing(x[j]) && continue
                    push!(dev, (g, y, c, x[j], sum(Z[(r, c)] for r in vcat(GROUPS, VA_ROWS))))
                end
            end
            @info "fetched" g flow
        end
    end

    csv = joinpath(OUT_DIR, "figaro_domestic.csv")
    open(csv, "w") do io
        println(io, join(vcat("geo", "year", "row", GROUPS), ","))
        foreach(r -> println(io, join(r, ",")), rows)
    end
    # imported inputs (the residual) must be ≥ 0: report the worst
    dev.imports = dev.P1 .- dev.inputs
    neg = dev[dev.imports .< -1e-3 .* abs.(dev.P1), :]
    years = combine(groupby(DataFrame(geo = [r[1] for r in rows], year = parse.(Int, [r[2] for r in rows])), :geo),
                    :year => (y -> "$(minimum(y))–$(maximum(y))") => :years)
    prov = joinpath(OUT_DIR, "figaro_domestic_PROVENANCE.md")
    open(prov, "w") do io
        print(io, """
        # FIGARO domestic input-output blocks: provenance

        > Source: Eurostat, EU inter-country input-output tables at basic
        > prices, industry by industry (FIGARO; dataflows
        > `$(join(FLOWS, "`, `"))`), and output at basic prices (`P1`) from
        > `NAMA_10_A64`, extracted $(Dates.today()) from the SDMX dissemination API.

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
        Below the $(length(GROUPS)) supplier rows come FIGARO's value-added
        and tax rows of the same columns (`D1` compensation of employees,
        `B2A3G` operating surplus and mixed income, gross, `D29X39` other
        net taxes on production, `D21X31` net taxes on products, `OP_RES`
        and `OP_NRES` purchases of residents abroad and of non-residents),
        and `P1`, output at basic prices from the national accounts (equal
        to FIGARO's column totals). Imported inputs are the residual,
        `P1` less every other row. Built by `data/build_figaro_domestic.jl`.
        Values are stored to six significant figures.

        Imported inputs come out below −0.1% of output in $(nrow(neg)) of
        $(nrow(dev)) country-year-groups.

        | country | years |
        |---|---|
        """)
        for r in eachrow(years)
            println(io, "| $(r.geo) | $(r.years) |")
        end
    end
    @info "wrote" csv prov rows = length(rows) negative_imports = nrow(neg)
end

main()
