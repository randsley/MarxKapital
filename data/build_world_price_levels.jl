# ============================================================================
# Builds data/world_price_levels.csv: the price level of every area of
# FIGARO's world table, 2010–2022, so that the world MELT of notebook 19 and
# the techno-feudalism working paper can be measured at purchasing-power
# parities as well as at market exchange rates.
#
#     julia --project=. data/build_world_price_levels.jl [output folder]
#
# The price level of an area is its GDP at market exchange rates over its GDP
# at purchasing-power parities, both in current US dollars (World Bank, World
# Development Indicators, NY.GDP.MKTP.CD and NY.GDP.MKTP.PP.CD; the United
# States = 1). The rest of the world's is the world's GDP less every FIGARO
# country's, at market rates over the same at PPP. Dividing an area's euros
# by its price level values its output at the prices of the United States.
#
# Needs network (the World Bank API, which needs no key). Writes the CSV and
# world_price_levels_PROVENANCE.md next to this file, or into the folder
# given as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
include(joinpath(@__DIR__, "figaro_common.jl"))

const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]
const YEARS = 2010:2022
const AREAS = vcat(EU27, TIM, BALKANS)
const INDICATORS = ["NY.GDP.MKTP.CD" => :gdp_usd, "NY.GDP.MKTP.PP.CD" => :gdp_ppp]

"""One World Bank indicator for the ISO3 codes `codes`: Dict (iso3, year) => value."""
function wdi(indicator, codes)
    url = "https://api.worldbank.org/v2/country/$(join(codes, ";"))/indicator/$indicator" *
          "?format=json&date=$(first(YEARS)):$(last(YEARS))&per_page=5000"
    body = String(HTTP.get(url; readtimeout = 300, retry = true, retries = 3).body)
    occursin("\"message\"", first(body, 300)) && error("World Bank API: $(first(body, 300))")
    out = Dict{Tuple{String, Int}, Float64}()
    # records look like {"indicator":{...},"country":{...},"countryiso3code":"USA","date":"2019","value":2.1e13,...}
    for m in eachmatch(r"\"countryiso3code\":\"(\w+)\",\"date\":\"(\d{4})\",\"value\":([-0-9.eE+]+)", body)
        out[(m.captures[1], parse(Int, m.captures[2]))] = parse(Float64, m.captures[3])
    end
    return out
end

function main()
    codes = vcat([ISO3[c] for c in AREAS], ["WLD"])
    D = Dict(col => wdi(ind, codes) for (ind, col) in INDICATORS)
    rows = DataFrame(geo = String[], year = Int[], gdp_usd = Float64[], gdp_ppp = Float64[], price_level = Float64[])
    missing_rows = String[]
    for y in YEARS
        known = Dict(col => 0.0 for (_, col) in INDICATORS)
        for c in AREAS
            k = (ISO3[c], y)
            if !all(haskey(D[col], k) for (_, col) in INDICATORS)
                push!(missing_rows, "$c $y")
                continue
            end
            u, p = D[:gdp_usd][k], D[:gdp_ppp][k]
            known[:gdp_usd] += u; known[:gdp_ppp] += p
            push!(rows, (c, y, u, p, u / p))
        end
        u = D[:gdp_usd][("WLD", y)] - known[:gdp_usd]
        p = D[:gdp_ppp][("WLD", y)] - known[:gdp_ppp]
        push!(rows, ("WRL_REST", y, u, p, u / p))
    end
    isempty(missing_rows) || @warn "no GDP for" missing_rows
    sort!(rows, [:geo, :year])
    CSV.write(joinpath(OUT_DIR, "world_price_levels.csv"), rows)
    open(joinpath(OUT_DIR, "world_price_levels_PROVENANCE.md"), "w") do io
        println(io, "# Price levels of FIGARO's world areas: provenance\n")
        println(io, "> Source: World Bank, World Development Indicators, GDP in current US dollars")
        println(io, "> (`NY.GDP.MKTP.CD`) and at purchasing-power parities in current international")
        println(io, "> dollars (`NY.GDP.MKTP.PP.CD`), $(first(YEARS))–$(last(YEARS)). Extracted $(Dates.today()) from the")
        println(io, "> World Bank API by `data/build_world_price_levels.jl`.\n")
        println(io, "`price_level` = `gdp_usd / gdp_ppp` (the United States = 1). `WRL_REST` is the")
        println(io, "world (`WLD`) less the $(length(AREAS)) FIGARO countries, at market rates over the same at PPP.")
        isempty(missing_rows) || println(io, "\nNo GDP published for: ", join(missing_rows, ", "), ".")
    end
    @info "price levels written" rows = nrow(rows) missing = length(missing_rows)
end

main()
