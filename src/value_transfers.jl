# ============================================================================
# Value transfers between sectors: surplus value produced against profit
# appropriated.
#
# With the New Interpretation's monetary expression of labor time (MELT),
# `μ = ΣVA / ΣL` over the sectors chosen, a sector whose workers put in `L`
# hours produces value added `μ·L` and surplus value `s = μ·L − W`. It
# appropriates profit `Π = VA − W`. The difference is the transfer
#
#     T = Π − s,                        Σ T = 0 in every country-year,
#
# split against the profit the sector would earn at the average rate of
# profit, `Π* = r̄·K` with `r̄ = ΣΠ/ΣK`:
#
#     P_transfer = Π* − s   (explained by capital intensity: prices of
#                            production redistribute surplus value toward
#                            capital-intensive sectors)
#     rent       = Π − Π*   (the residual: profit above or below the average
#                            rate on the sector's capital), Σ rent = 0.
#
# `T = P_transfer + rent`. A sector that captures value produced elsewhere,
# beyond what its capital intensity explains, has a positive and persistent
# `rent`. Labor is direct hours worked (not vertically integrated labor
# values), so the sums hold with any input-output structure.
#
# Hours can count the same in every sector (`labor = :hours`) or be weighted
# by the sector's wage per hour relative to the average (`:wage_weighted`,
# complex labor reduced to simple labor by relative wages). The second gives
# `s = e·W` with one rate of surplus value `e = ΣΠ/ΣW`, so it attributes no
# transfer to wage differences; `rent` is the same under both.
# ============================================================================

"""
    compute_value_transfers(raw; sections, countries = nothing, profit = :net,
                            capital = :K, self_employed = :excluded, labor = :hours)

The value-transfer decomposition per country, sector and year, from a
sectoral extract with columns `section, year, GVA, compensation, CFC,
capital_stock, hours` (plus `geo` for several countries, `employment,
employees` for `self_employed = :imputed` and `hours_employees` for
`:imputed_hours`), as in `data/eurostat_eu_sectors.csv`. Without a `geo`
column the extract is one country (`geo = ""` in the result).

Within each country-year, over the `sections` chosen (e.g. the market
sectors, `setdiff(NACE_SECTIONS, NON_MARKET_SECTIONS)`):

- wages `W` = compensation of employees; `self_employed = :imputed` counts
  each self-employed worker at the average employee's compensation of the
  section (`W·employment/employees`), `:imputed_hours` per hour worked
  (`W·hours/hours_employees`);
- profit `Π = GVA − W − CFC` (`profit = :net`) or `GVA − W` (`:gross`), and
  value added `VA = W + Π` (net or gross to match);
- the MELT `μ = ΣVA/ΣL`, with `L` = hours worked by everyone employed
  (`labor = :hours`), or those hours weighted by the sector's wage per hour
  relative to the average, `L·(W/L)/(ΣW/ΣL)` (`labor = :wage_weighted`),
  which gives `s = W·ΣΠ/ΣW`, an equal rate of surplus value everywhere;
- surplus value produced `s = μL − W` and the transfer `T = Π − s`;
- the average rate of profit `r̄ = ΣΠ/ΣB` on the capital base `B` = the
  net capital stock at the end of the year before (`capital = :K`) or that
  plus wages (`capital = :KV`, the `r = S/(K + V)` of the mobility panel),
  or the stock net of intellectual property products, `capital_stock −
  capital_IPP` (`capital = :K_tangible`: software, databases and R&D not
  counted as capital; profit still nets their depreciation, which is in
  `CFC`);
- profit at the average rate `Π* = r̄·B`, the capital-intensity transfer
  `P_transfer = Π* − s` and the residual `rent = Π − Π*`.

Returns a long DataFrame, one row per country, section and year from the
second year of each country on: `geo, section, year, L, W, VA, profit, K`
(the lagged stock, tangible only with `:K_tangible`), `melt, s, T, rbar, profit_star, P_transfer, rent`, and
the normalizations `rent_share = rent/Π`, `rent_K = 100·rent/K` (% of
capital) and `rent_total = rent/ΣΠ`. Flows in million euros and hours in
thousands, as in the extract. Errors if a section, a year inside a
country's range, or a value needed is missing. `check_value_transfers`
checks the two adding-up identities.
"""
function compute_value_transfers(raw::AbstractDataFrame; sections, countries = nothing,
                                 profit::Symbol = :net, capital::Symbol = :K,
                                 self_employed::Symbol = :excluded, labor::Symbol = :hours)
    _check_self_employed(self_employed; hours_ok = true)
    labor in (:hours, :wage_weighted) ||
        throw(ArgumentError("labor must be :hours or :wage_weighted, got :$labor"))
    profit in (:net, :gross) || throw(ArgumentError("profit must be :net or :gross, got :$profit"))
    capital in (:K, :KV, :K_tangible) ||
        throw(ArgumentError("capital must be :K, :KV or :K_tangible, got :$capital"))
    secs = String.(collect(sections))
    isempty(secs) && throw(ArgumentError("no sections"))
    needed = [:GVA, :compensation, :CFC, :capital_stock, :hours]
    self_employed == :imputed && append!(needed, [:employment, :employees])
    self_employed == :imputed_hours && push!(needed, :hours_employees)
    capital == :K_tangible && push!(needed, :capital_IPP)
    for c in needed
        string(c) in names(raw) || throw(ArgumentError("the extract has no column $c"))
    end
    has_geo = "geo" in names(raw)
    geos = has_geo ? (countries === nothing ? sort(unique(String.(raw.geo))) : String.(collect(countries))) :
                     (countries === nothing ? [""] :
                      throw(ArgumentError("countries given but the extract has no geo column")))

    out = DataFrame(geo = String[], section = String[], year = Int[], L = Float64[], W = Float64[],
                    VA = Float64[], profit = Float64[], K = Float64[], melt = Float64[], s = Float64[],
                    T = Float64[], rbar = Float64[], profit_star = Float64[], P_transfer = Float64[],
                    rent = Float64[], rent_share = Float64[], rent_K = Float64[], rent_total = Float64[])
    for g in geos
        d = has_geo ? raw[String.(raw.geo) .== g, :] : raw
        nrow(d) == 0 && throw(ArgumentError("no rows for country $g"))
        years = sort(unique(Int.(d.year)))
        years == first(years):last(years) ||
            error("$g: years missing inside $(first(years))–$(last(years))")
        length(years) >= 2 || error("$g: at least 2 years are needed, got $(length(years))")
        row = Dict((String(r.section), Int(r.year)) => i for (i, r) in enumerate(eachrow(d)))
        for s in secs, y in years
            haskey(row, (s, y)) || error("$g: no data for section $s in $y")
        end
        function grid(col)
            v = [d[row[(s, y)], col] for s in secs, y in years]
            k = findfirst(ismissing, v)
            k === nothing || error("$g: no $col for section $(secs[k[1]]) in $(years[k[2]])")
            return Float64.(v)
        end

        W = grid(:compensation)
        if self_employed != :excluded
            all_, emp = self_employed == :imputed ? (grid(:employment), grid(:employees)) :
                                                    (grid(:hours), grid(:hours_employees))
            ratio = _self_employed_ratio.(all_, emp)
            k = findfirst(isnan, ratio)
            k === nothing || error("$g: self_employed=:$self_employed needs employment ≥ employees > 0 " *
                                   "(section $(secs[k[1]]), $(years[k[2]]))")
            W = W .* ratio
        end
        Π = grid(:GVA) .- W
        profit == :net && (Π = Π .- grid(:CFC))
        VA = W .+ Π
        L = grid(:hours)
        any(L .<= 0) && error("$g: hours worked must be positive")
        Kst = grid(:capital_stock)
        if capital == :K_tangible
            Kst = Kst .- grid(:capital_IPP)
            k = findfirst(<=(0), Kst)
            k === nothing || error("$g: tangible capital must be positive (section $(secs[k[1]]), $(years[k[2]]))")
        end

        t = 2:length(years)
        K = Kst[:, t .- 1]
        B = capital == :KV ? K .+ W[:, t] : K
        Πt, Wt, Lt, VAt = Π[:, t], W[:, t], L[:, t], VA[:, t]
        if labor == :wage_weighted                # L·(W/L)/w̄ = W/w̄, w̄ = ΣW/ΣL
            Lt = Wt ./ (sum(Wt; dims = 1) ./ sum(Lt; dims = 1))
        end
        melt = vec(sum(VAt; dims = 1) ./ sum(Lt; dims = 1))
        s = melt' .* Lt .- Wt
        T = Πt .- s
        ΣΠ = vec(sum(Πt; dims = 1))
        r̄ = ΣΠ ./ vec(sum(B; dims = 1))
        Πstar = r̄' .* B
        rent = Πt .- Πstar
        for (j, yr) in enumerate(years[t]), (i, sec) in enumerate(secs)
            push!(out, (g, sec, yr, Lt[i, j], Wt[i, j], VAt[i, j], Πt[i, j], K[i, j], melt[j], s[i, j],
                        T[i, j], r̄[j], Πstar[i, j], Πstar[i, j] - s[i, j], rent[i, j],
                        rent[i, j] / Πt[i, j], 100 * rent[i, j] / K[i, j], rent[i, j] / ΣΠ[j]))
        end
    end
    return out
end

"""
    check_value_transfers(P)

The adding-up identities of `compute_value_transfers` in every country-year
of the panel `P`: `Σ T = 0`, `Σ rent = 0` and `T = P_transfer + rent` row
by row, each relative to the country-year's total absolute profit (a
sector's own profit can be near zero). Returns `(T, rent, split)`, the
largest relative deviation of each; all three are of the order of rounding
error when the panel is consistent.
"""
function check_value_transfers(P::AbstractDataFrame)
    devT, devR, devS = 0.0, 0.0, 0.0
    for d in groupby(P, [:geo, :year])
        scale = sum(abs, d.profit)
        devT = max(devT, abs(sum(d.T)) / scale)
        devR = max(devR, abs(sum(d.rent)) / scale)
        devS = max(devS, maximum(abs.(d.T .- d.P_transfer .- d.rent)) / scale)
    end
    return (T = devT, rent = devR, split = devS)
end

"""
    split_sections(sectors, a64; split = ["J" => ["J58-J60", "J61", "J62_J63"]],
                   require = [:GVA, :compensation, :CFC, :capital_stock, :hours])

A sectoral panel in which each section named in `split` is replaced by its
industries, ready for `compute_value_transfers` (the industries go in the
`section` column). `sectors` is the section extract
(`data/eurostat_eu_sectors.csv`), `a64` the industry extract
(`data/eurostat_eu_a64.csv`: `geo, industry, year` and the same value
columns). An industry code that is not in `a64` (at most one per section,
e.g. `"C" => ["C20", "C_other"]`) is the residual: the section minus the
other industries listed, column by column.

For each country it keeps the longest run of consecutive years (the latest,
on a tie) in which every industry of every split has a value in every
`require` column, since the panel builders need consecutive years; a
country with no such year is dropped. Only the value columns the two
extracts share are kept. Returns `(data, years, dropped)`: the panel, a
`Dict` country → years kept, and the countries dropped.
"""
function split_sections(sectors::AbstractDataFrame, a64::AbstractDataFrame;
                        split = ["J" => ["J58-J60", "J61", "J62_J63"]],
                        require = [:GVA, :compensation, :CFC, :capital_stock, :hours])
    cols = Symbol.(intersect(names(sectors), names(a64)))
    vcols = setdiff(cols, [:geo, :section, :industry, :year, :capital_source])
    for c in require
        c in vcols || throw(ArgumentError("column $c is not in both extracts"))
    end
    for (parent, parts) in split
        missing_parts = [p for p in parts if !(p in String.(a64.industry))]
        length(missing_parts) <= 1 ||
            throw(ArgumentError("section $parent: at most one residual industry, got $(join(missing_parts, ", "))"))
        isempty(parts) && throw(ArgumentError("section $parent: no industries"))
    end
    sec = Dict((String(r.geo), String(r.section), Int(r.year)) => r for r in eachrow(sectors))
    ind = Dict((String(r.geo), String(r.industry), Int(r.year)) => r for r in eachrow(a64))
    val(r, c) = r === nothing ? missing : r[c]

    """Values of industry `p` of section `parent` in (g, y): a row of a64, or the residual."""
    function part_values(g, parent, parts, p, y)
        haskey(ind, (g, p, y)) && return Dict(c => val(ind[(g, p, y)], c) for c in vcols)
        haskey(sec, (g, parent, y)) || return Dict(c => missing for c in vcols)
        others = [get(ind, (g, q, y), nothing) for q in parts if q != p]
        Dict(c => val(sec[(g, parent, y)], c) - sum(val(o, c) for o in others) for c in vcols)
    end

    out = DataFrame([:geo => String[], :section => String[], :year => Int[]])
    for c in vcols
        out[!, c] = Union{Missing, Float64}[]
    end
    years_kept = Dict{String, UnitRange{Int}}()
    dropped = String[]
    for g in sort(unique(String.(sectors.geo)))
        ys = sort(unique(Int.(sectors.year[String.(sectors.geo) .== g])))
        vals = Dict((parent, p, y) => part_values(g, parent, parts, p, y)
                    for (parent, parts) in split for p in parts for y in ys)
        ok(y) = all(!ismissing(vals[(parent, p, y)][c]) for (parent, parts) in split for p in parts for c in require)
        best, start = 0:-1, nothing                 # longest run of consecutive complete years
        for (i, y) in enumerate(ys)
            if ok(y)
                (start === nothing || y != ys[i-1] + 1) && (start = y)
                length(start:y) >= length(best) && (best = start:y)
            else
                start = nothing
            end
        end
        if isempty(best)
            push!(dropped, g)
            continue
        end
        years_kept[g] = best
        parents = first.(split)
        for y in best
            for s in sort(unique(String.(sectors.section[String.(sectors.geo) .== g])))
                if s in parents
                    parts = last(split[findfirst(==(s), parents)])
                    for p in parts
                        v = vals[(s, p, y)]
                        push!(out, (; geo = g, section = p, year = y, (c => v[c] for c in vcols)...))
                    end
                else
                    r = sec[(g, s, y)]
                    push!(out, (; geo = g, section = s, year = y, (c => r[c] for c in vcols)...))
                end
            end
        end
    end
    return (data = out, years = years_kept, dropped = dropped)
end
