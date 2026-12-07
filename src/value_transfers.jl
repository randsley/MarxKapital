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

"""
    compute_net_investment_ratio(ameco; countries = nothing)

Durand's aggregate investment series from an AMECO extract with columns
`country, year, GFCF, CFC, GDP_current` (as in `data/ameco_eu27.csv`): net
fixed capital formation over net domestic product, `(GFCF − CFC)/(GDP − CFC)`,
per country and year, for the total economy (the extract has no private
split). Rows with a value missing are skipped. Returns `country, year,
net_investment, net_output, ratio`.
"""
function compute_net_investment_ratio(ameco::AbstractDataFrame; countries = nothing)
    for c in (:country, :year, :GFCF, :CFC, :GDP_current)
        string(c) in names(ameco) || throw(ArgumentError("the extract has no column $c"))
    end
    d = ameco[.!ismissing.(ameco.GFCF) .& .!ismissing.(ameco.CFC) .& .!ismissing.(ameco.GDP_current), :]
    countries === nothing || (d = d[in.(String.(d.country), Ref(String.(collect(countries)))), :])
    out = DataFrame(country = String.(d.country), year = Int.(d.year),
                    net_investment = Float64.(d.GFCF .- d.CFC), net_output = Float64.(d.GDP_current .- d.CFC))
    out.ratio = out.net_investment ./ out.net_output
    return sort!(out, [:country, :year])
end

"""
    compute_net_investment(raw; sections, countries = nothing)

Net investment by country, section and year, total and split between
intellectual property products (IPP: software and databases, R&D, other
IPP) and tangible assets, from a sectoral extract with the columns of
`data/eurostat_eu_sectors.csv`: `GVA, CFC, GFCF, GFCF_IPP, capital_stock,
capital_pyr, capital_IPP, capital_IPP_pyr` (plus `geo`).

The total is the flow, `net_investment = GFCF − CFC`. Eurostat no longer
publishes consumption of fixed capital by asset, so the IPP part comes from
the IPP stock: the end-of-year stock at the previous year's prices less
the stock a year earlier, `K_pyrₜ − Kₜ₋₁`, is net investment in volume
(with any other change in volume) at the prices of t−1, revalued to the
prices of t by `Kₜ/K_pyrₜ`. Tangible net investment is the total less the
IPP part, and `CFC_IPP = GFCF_IPP − net_investment_IPP` is the IPP
depreciation this implies (`delta_IPP` = that over the IPP stock a year
earlier, a plausibility check: a rate of roughly 0.15–0.45 is what
software and R&D lives give). `net_investment_stock` is the total measured
from the stocks in the same way, as a check on the flow (they differ by
other changes in volume and by revisions that break the stock series).

Returns, from the second year of each country-section, `geo, section,
year, NVA` (net value added `GVA − CFC`), `net_investment,
net_investment_IPP, net_investment_tangible, net_investment_stock,
GFCF_IPP, CFC_IPP, delta_IPP`, and the ratios to `NVA` `ratio`,
`ratio_IPP`, `ratio_tangible`, `ratio_stock`. A missing value leaves
`missing` in the columns it enters. Aggregate with
`net_investment_by_country`.
"""
function compute_net_investment(raw::AbstractDataFrame; sections, countries = nothing)
    vals = (:GVA, :CFC, :GFCF, :GFCF_IPP, :capital_stock, :capital_pyr, :capital_IPP, :capital_IPP_pyr)
    for c in (:section, :year, vals...)
        string(c) in names(raw) || throw(ArgumentError("the extract has no column $c"))
    end
    secs = String.(collect(sections))
    isempty(secs) && throw(ArgumentError("no sections"))
    geo = "geo" in names(raw) ? String.(raw.geo) : fill("", nrow(raw))
    keep = in.(String.(raw.section), Ref(secs)) .& (countries === nothing ? trues(nrow(raw)) :
                                                     in.(geo, Ref(String.(collect(countries)))))
    d = DataFrame(geo = geo[keep], section = String.(raw.section[keep]), year = Int.(raw.year[keep]))
    for c in vals
        d[!, c] = Union{Missing, Float64}[ismissing(x) ? missing : Float64(x) for x in raw[keep, c]]
    end
    prev = Dict((r.geo, r.section, r.year) => r for r in eachrow(d))
    stockinv(K, Kpyr, Kprev) = (ismissing(K) || ismissing(Kpyr) || ismissing(Kprev) || Kpyr == 0) ? missing :
                               (Kpyr - Kprev) * K / Kpyr
    T = Union{Missing, Float64}
    out = DataFrame(geo = String[], section = String[], year = Int[], NVA = T[], net_investment = T[],
                    net_investment_IPP = T[], net_investment_tangible = T[], net_investment_stock = T[],
                    GFCF_IPP = T[], CFC_IPP = T[], delta_IPP = T[])
    for r in eachrow(sort(d, [:geo, :section, :year]))
        p = get(prev, (r.geo, r.section, r.year - 1), nothing)
        p === nothing && continue
        ni = r.GFCF - r.CFC
        nip = stockinv(r.capital_IPP, r.capital_IPP_pyr, p.capital_IPP)
        cfcp = r.GFCF_IPP - nip
        δ = (ismissing(cfcp) || ismissing(p.capital_IPP) || p.capital_IPP <= 0) ? missing : cfcp / p.capital_IPP
        push!(out, (r.geo, r.section, r.year, r.GVA - r.CFC, ni, nip, ni - nip,
                    stockinv(r.capital_stock, r.capital_pyr, p.capital_stock), r.GFCF_IPP, cfcp, δ))
    end
    out.ratio = out.net_investment ./ out.NVA
    out.ratio_IPP = out.net_investment_IPP ./ out.NVA
    out.ratio_tangible = out.net_investment_tangible ./ out.NVA
    out.ratio_stock = out.net_investment_stock ./ out.NVA
    return out
end

"""
    net_investment_by_country(N; check = false)

Sums the result of `compute_net_investment` over sections, per country and
year, keeping only country-years with the flows and the IPP split present
in every section (with `check = true`, also the stock-based total), and
returns `geo, year, NVA, net_investment, net_investment_IPP,
net_investment_tangible, net_investment_stock, GFCF_IPP` and the ratios to
`NVA` `ratio, ratio_IPP, ratio_tangible, ratio_stock, ratio_GFCF_IPP`
(`net_investment_stock` and `ratio_stock` are `missing` where a section
lacks them and `check = false`).
"""
function net_investment_by_country(N::AbstractDataFrame; check::Bool = false)
    need = [:NVA, :net_investment, :net_investment_IPP, :net_investment_tangible, :GFCF_IPP]
    check && push!(need, :net_investment_stock)
    s(x) = any(ismissing, x) ? missing : sum(x)
    A = combine(groupby(N, [:geo, :year]),
                (c => s => c for c in vcat(need, check ? Symbol[] : [:net_investment_stock]))...)
    A = dropmissing(A, need)
    A.ratio = A.net_investment ./ A.NVA
    A.ratio_IPP = A.net_investment_IPP ./ A.NVA
    A.ratio_tangible = A.net_investment_tangible ./ A.NVA
    A.ratio_stock = A.net_investment_stock ./ A.NVA
    A.ratio_GFCF_IPP = A.GFCF_IPP ./ A.NVA
    return sort!(A, [:geo, :year])
end
