# ============================================================================
# Builds data/figaro_labor_values.csv and data/figaro_embodied_hours.csv:
# labour values of the EU's industries from Eurostat's inter-country
# input-output tables (FIGARO, industry by industry), with the labour embodied
# in inputs bought from other EU countries (`international_labor_values`,
# src/value_transfers.jl), next to the domestic labour values of the same
# table, for every EU country and year published.
#
#     julia --project=. data/build_figaro_labor_values.jl [output folder]
#
# The system is the EU's 27 countries × the 23 groups of the value-transfer
# test (data/figaro_groups.jl). Inputs from outside the EU carry no labour:
# Eurostat publishes hours for EU countries only. They are kept as the
# non-EU import content of each industry.
#
# Needs network the first time: the four FIGARO dataflows, downloaded whole
# (compressed SDMX-CSV, about 200 MB each) into a cache outside the repository
# (FIGARO_CACHE, default ~/.cache/marxkapital/figaro), and hours worked
# (NAMA_10_A64_E). Only the derived results are written to data/; the raw
# table is not redistributed. Writes the two CSVs and
# figaro_labor_values_PROVENANCE.md next to this file, or into the folder
# given as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
include(joinpath(@__DIR__, "figaro_groups.jl"))
using Printf

const FLOWS = get(ENV, "FIGARO_FLOWS", "") == "" ?
              ["NAIO_10_FCP_II1", "NAIO_10_FCP_II2", "NAIO_10_FCP_II3", "NAIO_10_FCP_II4"] :
              split(ENV["FIGARO_FLOWS"], ",")      # e.g. to try one dataflow
const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]
const CACHE = get(ENV, "FIGARO_CACHE", joinpath(homedir(), ".cache", "marxkapital", "figaro"))
const EU27 = ["AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HR", "HU", "IE", "IT",
              "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"]
const NC, NG = length(EU27), length(GROUPS)
const CIDX = Dict(c => k for (k, c) in enumerate(EU27))
const GIDX = Dict(g => k for (k, g) in enumerate(GROUPS))
idx(c, g) = (CIDX[c] - 1) * NG + GIDX[g]          # position in the 27·23 system

function cached(flow)
    mkpath(CACHE)
    f = joinpath(CACHE, lowercase(flow) * ".csv.gz")
    isfile(f) && return f
    url = "$EUROSTAT_SDMX_BASE_URL/data/$flow?format=SDMX-CSV&compressed=true"
    @info "downloading" flow url
    tmp = f * ".part"
    run(`curl -s --retry 3 --max-time 7200 -o $tmp $url`)
    mv(tmp, f)
    return f
end

"""Reads one dataflow and adds its years to `T` (year → (Z, leak, va, wages, surplus))."""
function read_flow!(T, file)
    gcode = Dict{String, Union{Nothing, Int}}()       # FIGARO code → group index (memoised)
    gi(code) = get!(() -> (g = group(code); g === nothing ? nothing : GIDX[g]), gcode, code)
    io = open(`gzip -dc $file`)
    header = split(readline(io), ',')
    col(name) = findfirst(==(name), header)
    iu, ia, cd, co, ty, ov = col("ind_use"), col("ind_ava"), col("c_dest"), col("c_orig"), col("TIME_PERIOD"),
                             col("OBS_VALUE")
    n = 0
    for line in eachline(io)
        n += 1
        f = split(line, ',')
        dest = f[cd]
        haskey(CIDX, dest) || continue                  # only EU users
        u = gi(f[iu]); u === nothing && continue        # industries only, no final demand
        isempty(f[ov]) && continue
        v = parse(Float64, f[ov])
        y = parse(Int, f[ty])
        Z, leak, va, wages, surplus = get!(() -> (zeros(NC * NG, NC * NG), zeros(NC * NG), zeros(NC * NG),
                                                   zeros(NC * NG), zeros(NC * NG)), T, y)
        j = (CIDX[dest] - 1) * NG + u
        orig = f[co]
        if orig == "DOM"
            va[j] += v                                  # value added, taxes and adjustments
            f[ia] == "D1" && (wages[j] += v)            # compensation of employees
            f[ia] == "B2A3G" && (surplus[j] += v)       # gross operating surplus and mixed income
        elseif haskey(CIDX, orig)
            r = gi(f[ia]); r === nothing && continue
            Z[(CIDX[orig] - 1) * NG + r, j] += v
        else
            r = gi(f[ia]); r === nothing && continue
            leak[j] += v                                # inputs from outside the EU
        end
    end
    close(io)
    @info "read" file lines = n
end

"""Hours worked (thousand) by EU country, group and year, with the imputations made."""
function hours(T)
    codes = ["TOTAL", "C", "C20", "J", "J58-J60", "J58", "J59_J60", "J61", "J62_J63", "T", NACE_SECTIONS...]
    H = _fetch_eurostat_sections_by_geo("NAMA_10_A64_E", "A.THS_HW.." * "EMP_DC." * join(EU27, "+");
                                        readtimeout = 600, codes = codes)
    years = sort(collect(keys(T)))
    raw(c, s, y) = get(get(get(H, c, Dict()), s, Dict()), y, missing)
    out = Dict{Int, Vector{Float64}}()
    imputed = DataFrame(geo = String[], year = Int[], group = String[], rule = String[])
    for y in years
        Z, leak, va = T[y]
        x = vec(sum(Z; dims = 1)) .+ leak .+ va
        h = fill(NaN, NC * NG)
        for c in EU27
            xi(g) = x[idx(c, g)]
            # sections other than C and J, as published
            for g in GROUPS
                (g in ("C20", "C_other") || startswith(g, "J")) && continue
                h[idx(c, g)] = coalesce(raw(c, g, y), NaN)
            end
            # C: C20 and the rest, split by output where C20 is missing
            C = raw(c, "C", y); C20 = raw(c, "C20", y)
            if !ismissing(C)
                if ismissing(C20)
                    s = xi("C20") + xi("C_other")
                    C20 = s > 0 ? C * xi("C20") / s : 0.0
                    push!(imputed, (c, y, "C20", "share of C by output"))
                    push!(imputed, (c, y, "C_other", "share of C by output"))
                end
                h[idx(c, "C20")] = C20; h[idx(c, "C_other")] = C - C20
            end
            # J: the published industries, the residual split by output among the missing ones
            J = raw(c, "J", y)
            if !ismissing(J)
                j58 = raw(c, "J58-J60", y)
                ismissing(j58) && !ismissing(raw(c, "J58", y)) && !ismissing(raw(c, "J59_J60", y)) &&
                    (j58 = raw(c, "J58", y) + raw(c, "J59_J60", y))
                known = Dict("J58-J60" => j58, "J61" => raw(c, "J61", y), "J62_J63" => raw(c, "J62_J63", y))
                miss = [g for (g, v) in known if ismissing(v)]
                rest = J - sum(v for (g, v) in known if !ismissing(v); init = 0.0)
                s = sum(xi(g) for g in miss; init = 0.0)
                for (g, v) in known
                    if ismissing(v)
                        h[idx(c, g)] = s > 0 ? max(rest, 0.0) * xi(g) / s : 0.0
                        push!(imputed, (c, y, g, "residual of J by output"))
                    else
                        h[idx(c, g)] = v
                    end
                end
            end
        end
        # anything still missing: the EU's hours per unit of output of the group that year
        for g in GROUPS
            k = [idx(c, g) for c in EU27]
            ok = [i for i in k if !isnan(h[i]) && x[i] > 0]
            ratio = isempty(ok) ? 0.0 : sum(h[ok]) / sum(x[ok])
            for c in EU27
                i = idx(c, g)
                if isnan(h[i])
                    h[i] = ratio * x[i]
                    x[i] > 0 && push!(imputed, (c, y, g, "EU hours per unit of output"))
                end
            end
        end
        out[y] = h
    end
    return out, imputed
end

function main()
    T = Dict{Int, NTuple{5, Any}}()
    for flow in FLOWS
        read_flow!(T, cached(flow))
    end
    H, imputed = hours(T)
    origin = repeat(EU27; inner = NG)
    rows = DataFrame(geo = String[], section = String[], year = Int[], output = Float64[], hours = Float64[],
                     lambda_domestic = Float64[], lambda_eu = Float64[], foreign_share = Float64[],
                     nonEU_content = Float64[], nonEU_content_domestic = Float64[], eu_y = Float64[],
                     dom_y = Float64[], W = Float64[],
                     profit = Float64[], eu_L = Float64[], eu_W = Float64[], eu_profit = Float64[],
                     eu_s_own = Float64[], eu_s_common = Float64[], dom_L = Float64[], dom_W = Float64[],
                     dom_profit = Float64[], dom_s_own = Float64[], dom_s_common = Float64[])
    emb = Vector{Vector{String}}()
    for y in sort(collect(keys(T)))
        Z, leak, va, wages, surplus = T[y]
        x = vec(sum(Z; dims = 1)) .+ leak .+ va
        l = H[y]                                        # hours worked (thousand)
        r = international_labor_values(Z, x, l, origin; leak = leak)
        # domestic: inputs from other EU countries carry no labour either
        same = origin .== permutedims(origin)
        Zd = Z .* same
        rd = international_labor_values(Zd, x, l, origin; leak = leak .+ vec(sum(Z .* .!same; dims = 1)))
        # transfers over the subsystems, EU-wide and domestic, gross profit
        te = international_transfers(Z, x, l, wages, surplus, origin; allow_negative = true)
        td = international_transfers(Zd, x, l, wages, surplus, origin; allow_negative = true)
        for c in EU27, g in GROUPS
            i = idx(c, g)
            x[i] > 0 || continue
            push!(rows, (c, g, y, x[i], l[i], rd.lambda[i], r.lambda[i], r.foreign[i], r.leak_content[i],
                         rd.leak_content[i], te.y[i], td.y[i], wages[i], surplus[i], te.L[i], te.W[i], te.profit[i], te.s_own[i],
                         te.s_common[i], td.L[i], td.W[i], td.profit[i], td.s_own[i], td.s_common[i]))
            push!(emb, vcat(c, g, string(y), [@sprintf("%.6g", r.embodied[k, i]) for k in eachindex(r.countries)]))
        end
        @info "solved" y rho = round(r.rho; digits = 3) sumT = (sum(filter(!isnan, te.T_own)), sum(filter(!isnan, te.T_common)))
    end

    f6(v) = @sprintf("%.6g", v)
    csv = joinpath(OUT_DIR, "figaro_labor_values.csv")
    open(csv, "w") do io
        println(io, join(names(rows), ","))
        for r in eachrow(rows)
            println(io, join([r.geo, r.section, r.year, (f6(r[c]) for c in names(rows)[4:end])...], ","))
        end
    end
    csv2 = joinpath(OUT_DIR, "figaro_embodied_hours.csv")
    open(csv2, "w") do io
        println(io, join(vcat("geo", "section", "year", EU27), ","))
        foreach(r -> println(io, join(r, ",")), emb)
    end
    imp = combine(groupby(imputed, [:geo, :group, :rule]), :year => (y -> "$(minimum(y))–$(maximum(y))") => :years)
    prov = joinpath(OUT_DIR, "figaro_labor_values_PROVENANCE.md")
    open(prov, "w") do io
        print(io, """
        # Labour values from FIGARO: provenance

        > Source: Eurostat, EU inter-country input-output tables at basic
        > prices, industry by industry (FIGARO; dataflows
        > `$(join(FLOWS, "`, `"))`), and hours worked by everyone employed
        > (`NAMA_10_A64_E`, `THS_HW`, `EMP_DC`), extracted $(Dates.today())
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
          $(count(<(0), rows.eu_y)) EU and $(count(<(0), rows.dom_y)) domestic
          country-group-years, where inventories were drawn down (sections:
          $(join(sort(unique(rows.section[(rows.eu_y .< 0) .| (rows.dom_y .< 0)])), ", "))); the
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
        group that year. The imputations ($(nrow(imputed)) country-group-years):

        | country | group | rule | years |
        |---|---|---|---|
        """)
        for r in eachrow(sort(imp, [:geo, :group]))
            println(io, "| $(r.geo) | $(r.group) | $(r.rule) | $(r.years) |")
        end
    end
    @info "wrote" csv csv2 prov rows = nrow(rows) imputations = nrow(imputed)
end

main()
