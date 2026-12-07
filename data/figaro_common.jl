# Shared by data/build_figaro_labor_values.jl (the EU system) and
# data/build_figaro_world_labor_values.jl (the world): FIGARO's four
# industry-by-industry dataflows, downloaded whole into a cache outside the
# repository, read into a system of countries × the 23 groups of the test,
# and Eurostat hours for the EU countries.

include(joinpath(@__DIR__, "figaro_groups.jl"))

const FLOWS = get(ENV, "FIGARO_FLOWS", "") == "" ?
              ["NAIO_10_FCP_II1", "NAIO_10_FCP_II2", "NAIO_10_FCP_II3", "NAIO_10_FCP_II4"] :
              split(ENV["FIGARO_FLOWS"], ",")      # e.g. to try one dataflow
const CACHE = get(ENV, "FIGARO_CACHE", joinpath(homedir(), ".cache", "marxkapital", "figaro"))
const EU27 = ["AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HR", "HU", "IE", "IT",
              "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"]
# the other countries of FIGARO's world table: those the OECD's Trade in Employment covers, and the Western Balkans
const TIM = ["AR", "AU", "BR", "CA", "CH", "CN", "ID", "IN", "JP", "KR", "MX", "NO", "RU", "SA", "TR", "UK", "US", "ZA"]
const BALKANS = ["AL", "ME", "MK", "RS"]
const ISO3 = Dict("AT" => "AUT", "BE" => "BEL", "BG" => "BGR", "CY" => "CYP", "CZ" => "CZE", "DE" => "DEU",
                  "DK" => "DNK", "EE" => "EST", "EL" => "GRC", "ES" => "ESP", "FI" => "FIN", "FR" => "FRA",
                  "HR" => "HRV", "HU" => "HUN", "IE" => "IRL", "IT" => "ITA", "LT" => "LTU", "LU" => "LUX",
                  "LV" => "LVA", "MT" => "MLT", "NL" => "NLD", "PL" => "POL", "PT" => "PRT", "RO" => "ROU",
                  "SE" => "SWE", "SI" => "SVN", "SK" => "SVK", "AR" => "ARG", "AU" => "AUS", "BR" => "BRA",
                  "CA" => "CAN", "CH" => "CHE", "CN" => "CHN", "ID" => "IDN", "IN" => "IND", "JP" => "JPN",
                  "KR" => "KOR", "MX" => "MEX", "NO" => "NOR", "RU" => "RUS", "SA" => "SAU", "TR" => "TUR",
                  "UK" => "GBR", "US" => "USA", "ZA" => "ZAF", "AL" => "ALB", "ME" => "MNE", "MK" => "MKD",
                  "RS" => "SRB")
const NG = length(GROUPS)
const GIDX = Dict(g => k for (k, g) in enumerate(GROUPS))

"""The countries of an input-output system and their positions."""
struct FigaroSystem
    countries::Vector{String}
    cidx::Dict{String, Int}
end
FigaroSystem(countries) = FigaroSystem(collect(countries), Dict(c => k for (k, c) in enumerate(countries)))
nsys(S::FigaroSystem) = length(S.countries) * NG
idx(S::FigaroSystem, c, g) = (S.cidx[c] - 1) * NG + GIDX[g]   # position in the system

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
function read_flow!(T, file, S::FigaroSystem)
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
        haskey(S.cidx, dest) || continue                # only users inside the system
        u = gi(f[iu]); u === nothing && continue        # industries only, no final demand
        isempty(f[ov]) && continue
        v = parse(Float64, f[ov])
        y = parse(Int, f[ty])
        n_ = nsys(S)
        Z, leak, va, wages, surplus = get!(() -> (zeros(n_, n_), zeros(n_), zeros(n_), zeros(n_), zeros(n_)), T, y)
        j = (S.cidx[dest] - 1) * NG + u
        orig = f[co]
        if orig == "DOM"
            va[j] += v                                  # value added, taxes and adjustments
            f[ia] == "D1" && (wages[j] += v)            # compensation of employees
            f[ia] == "B2A3G" && (surplus[j] += v)       # gross operating surplus and mixed income
        elseif haskey(S.cidx, orig)
            r = gi(f[ia]); r === nothing && continue
            Z[(S.cidx[orig] - 1) * NG + r, j] += v
        else
            r = gi(f[ia]); r === nothing && continue
            leak[j] += v                                # inputs from outside the system
        end
    end
    close(io)
    @info "read" file lines = n
end

"""Reads every dataflow into year → (Z, leak, va, wages, surplus) for the system `S`."""
function read_table(S::FigaroSystem)
    T = Dict{Int, NTuple{5, Any}}()
    for flow in FLOWS
        read_flow!(T, cached(flow), S)
    end
    return T
end

"""Gross output of every country-group of the system in year `y` (column totals)."""
system_output(T, y) = (t = T[y]; vec(sum(t[1]; dims = 1)) .+ t[2] .+ t[3])

"""Hours worked (thousand) by EU country, group and year in the system `S` (`NaN` for other countries),
with the imputations made."""
function eu_hours(T, S::FigaroSystem)
    codes = ["TOTAL", "C", "C20", "J", "J58-J60", "J58", "J59_J60", "J61", "J62_J63", "T", NACE_SECTIONS...]
    H = _fetch_eurostat_sections_by_geo("NAMA_10_A64_E", "A.THS_HW.." * "EMP_DC." * join(EU27, "+");
                                        readtimeout = 600, codes = codes)
    years = sort(collect(keys(T)))
    raw(c, s, y) = get(get(get(H, c, Dict()), s, Dict()), y, missing)
    out = Dict{Int, Vector{Float64}}()
    imputed = DataFrame(geo = String[], year = Int[], group = String[], rule = String[])
    for y in years
        x = system_output(T, y)
        h = fill(NaN, nsys(S))
        for c in EU27
            xi(g) = x[idx(S, c, g)]
            # sections other than C and J, as published
            for g in GROUPS
                (g in ("C20", "C_other") || startswith(g, "J")) && continue
                h[idx(S, c, g)] = coalesce(raw(c, g, y), NaN)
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
                h[idx(S, c, "C20")] = C20; h[idx(S, c, "C_other")] = C - C20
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
                        h[idx(S, c, g)] = s > 0 ? max(rest, 0.0) * xi(g) / s : 0.0
                        push!(imputed, (c, y, g, "residual of J by output"))
                    else
                        h[idx(S, c, g)] = v
                    end
                end
            end
        end
        # anything still missing: the EU's hours per unit of output of the group that year
        for g in GROUPS
            k = [idx(S, c, g) for c in EU27]
            ok = [i for i in k if !isnan(h[i]) && x[i] > 0]
            ratio = isempty(ok) ? 0.0 : sum(h[ok]) / sum(x[ok])
            for c in EU27
                i = idx(S, c, g)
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

