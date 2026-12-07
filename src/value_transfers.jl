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

"""
    io_coefficients(io, geo, year, sections)

The domestic input coefficients `A` (`sections × sections`, `A[i, j]` =
input of `i` per unit of output of `j`) and gross output `x` of one
country-year, from a table laid out as `data/figaro_domestic.csv` (columns
`geo, year, row` and one column per group; supplier rows named like the
groups, output in row `P1`). Inputs from groups outside `sections` are left
out, like imports. Returns `(A, x)`, or `nothing` if the country-year or an
output is missing.
"""
function io_coefficients(io::AbstractDataFrame, geo, year, sections)
    secs = String.(collect(sections))
    d = io[(String.(io.geo) .== geo) .& (io.year .== year), :]
    nrow(d) == 0 && return nothing
    for s in secs
        s in names(d) || throw(ArgumentError("the input-output table has no column $s"))
    end
    rowidx = Dict(String(r) => i for (i, r) in enumerate(d.row))
    (haskey(rowidx, "P1") && all(s -> haskey(rowidx, s), secs)) || return nothing
    x = [d[rowidx["P1"], s] for s in secs]
    any(v -> ismissing(v) || !(v > 0), x) && return nothing
    x = Float64.(x)
    Z = [Float64(coalesce(d[rowidx[i], j], 0.0)) for i in secs, j in secs]
    return (A = Z ./ x', x = x)
end

"""
    vertically_integrate(V, io)

The value-transfer decomposition of `compute_value_transfers` for
vertically integrated sectors (Pasinetti's subsystems) instead of
industries: each sector carries the labour, wages, profit and capital of
the domestic industries that supply it, directly and indirectly, in
proportion to what its net output requires. With `A` and `x` from
`io_coefficients` for the sections of `V` (inputs from other sections and
imports treated as outside the system), net output `y = (I − A)x` and the
Leontief inverse `M = (I − A)⁻¹`, every additive column `q` of `V` (`L, W,
VA, profit, K, s, T, profit_star, P_transfer, rent`) becomes
`(q ./ x)ᵀ·M·diag(y)`. The column sums are unchanged, and so are the MELT
and `r̄`, so `Σ T = Σ rent = 0` still hold, and `L` of a subsystem is
`λ·y` with the vertically integrated labour coefficients `λ = (L ./ x)ᵀM`
(design §3.1: labour values, here thousand hours per million euros).

Country-years without a table, or where the check fails (spectral radius
of `A` ≥ 1, a negative entry of `M` or of `y`), are left out and listed.
Returns `(data, problems)`: the panel, with the columns of `V` that
`compute_value_transfers` returns plus `lambda` and `y`, and a DataFrame
`geo, year, reason`.
"""
function vertically_integrate(V::AbstractDataFrame, io::AbstractDataFrame)
    additive = [:L, :W, :VA, :profit, :K, :s, :T, :profit_star, :P_transfer, :rent]
    keep = [:geo, :section, :year, :L, :W, :VA, :profit, :K, :melt, :s, :T, :rbar, :profit_star, :P_transfer,
            :rent, :rent_share, :rent_K, :rent_total]
    for c in keep
        string(c) in names(V) || throw(ArgumentError("V has no column $c (use compute_value_transfers)"))
    end
    out = DataFrame([c => (c in (:geo, :section) ? String[] : c == :year ? Int[] : Float64[]) for c in keep])
    out.lambda = Float64[]; out.y = Float64[]
    problems = DataFrame(geo = String[], year = Int[], reason = String[])
    for d in groupby(V, [:geo, :year]; sort = true)
        g, yr = String(d.geo[1]), Int(d.year[1])
        secs = String.(d.section)
        c = io_coefficients(io, g, yr, secs)
        if c === nothing
            push!(problems, (g, yr, "no input-output table"))
            continue
        end
        A, x = c
        ρ = maximum(abs, eigvals(A))
        if !(ρ < 1)
            push!(problems, (g, yr, "spectral radius $(round(ρ; digits = 3)) ≥ 1"))
            continue
        end
        M = inv(I - A)
        y = x .- A * x
        if any(<(-1e-9), M) || any(<(0), y)
            push!(problems, (g, yr, any(<(0), y) ? "negative net output" : "Hawkins–Simon fails"))
            continue
        end
        vi = Dict(col => vec((Float64.(d[!, col]) ./ x)' * M) .* y for col in additive)
        λ = vec((Float64.(d.L) ./ x)' * M)
        ΣΠ = sum(vi[:profit])
        for i in eachindex(secs)
            push!(out, (; geo = g, section = secs[i], year = yr, (col => vi[col][i] for col in additive)...,
                        melt = d.melt[i], rbar = d.rbar[i], rent_share = vi[:rent][i] / vi[:profit][i],
                        rent_K = 100 * vi[:rent][i] / vi[:K][i], rent_total = vi[:rent][i] / ΣΠ,
                        lambda = λ[i], y = y[i]))
        end
    end
    return (data = out, problems = problems)
end

"""
    international_labor_values(Z, x, L, origin; leak = nothing)

Labour values of an inter-country input-output system: `λ` solves
`λ(I − A) = l` with `A = Z ./ x'` and `l = L ./ x` over every
country-industry of the table (`Z[i, j]` inputs from country-industry `i` to
`j`, `x` gross output, `L` hours worked), so inputs bought from another
country carry that country's labour. `λ` is in hours per unit of output. `origin[i]` is the country of row/column `i`. Inputs from outside the
system (rows not in `Z`, e.g. imports from outside the EU) carry no labour:
they enter only through `x`.

Returns `(lambda, embodied, countries, foreign, leak_content, rho)`:
`embodied[c, j]` is the hours of country `countries[c]` embodied in a unit of
`j`'s output (columns sum to `lambda`); `foreign[j]` is the share of
`lambda[j]` worked outside `origin[j]`; with `leak` (a vector, inputs from
outside the system by column), `leak_content[j]` is those inputs, direct and
indirect, per unit of `j`'s output (`NaN`s without it). Industries with
`x[j] ≤ 0` are dropped from the system and get `NaN`. Throws if the
spectral radius of `A` is not below 1.
"""
function international_labor_values(Z::AbstractMatrix, x::AbstractVector, L::AbstractVector,
                                    origin::AbstractVector; leak = nothing)
    n = length(x)
    size(Z) == (n, n) && length(L) == n && length(origin) == n ||
        throw(DimensionMismatch("Z must be n×n and x, L, origin of length n"))
    act = findall(>(0), x)
    A = Matrix{Float64}(Z[act, act]) ./ Float64.(x[act])'
    ρ = maximum(abs, eigvals(A))
    ρ < 1 || throw(ArgumentError("spectral radius of A is $(round(ρ; digits = 4)) ≥ 1"))
    F = lu(I - A')
    countries = sort(unique(origin))
    o = origin[act]
    # one right-hand side per country of origin: its hours, zero elsewhere
    l = Float64.(L[act]) ./ Float64.(x[act])
    Lc = hcat([l .* (o .== c) for c in countries]...)
    E = F \ Lc                                           # (industries × countries)
    lam = fill(NaN, n); lam[act] = vec(sum(E; dims = 2))
    emb = fill(NaN, length(countries), n); emb[:, act] = E'
    own = [E[k, findfirst(==(o[k]), countries)] for k in eachindex(act)]
    foreign = fill(NaN, n); foreign[act] = 1 .- own ./ lam[act]
    lc = fill(NaN, n)
    if leak !== nothing
        length(leak) == n || throw(DimensionMismatch("leak must have length n"))
        lc[act] = F \ (Float64.(leak[act]) ./ Float64.(x[act]))
    end
    return (lambda = lam, embodied = emb, countries = countries, foreign = foreign, leak_content = lc, rho = ρ)
end

"""
    international_transfers(Z, x, L, W, profit, origin; allow_negative = false)

The value-transfer decomposition over the vertically integrated subsystems
of an inter-country input-output system. Each country-industry `j`'s
subsystem carries the hours, wages and profit of its whole supply chain
inside the system, `q_sub = ((q ./ x)ᵀ (I − A)⁻¹) .* y` with net output
`y = x − A x`, and produces surplus value valued two ways:

- `s_own`: each hour at the MELT of the country where it is worked,
  `μ_c = Σ_c (W + profit) / Σ_c L` (the New Interpretation country by
  country);
- `s_common`: every hour at the system's MELT, `μ = Σ(W + profit) / ΣL`
  (an hour is worth the same everywhere: the unequal-exchange reading).

`W` and `profit` (e.g. compensation and gross operating surplus) are flows by
country-industry; value added is their sum. Returns
`(y, L, W, profit, s_own, s_common, T_own, T_common, melt, melt_common,
countries, lambda, foreign)`, all but the MELTs by country-industry (`NaN`
where `x ≤ 0`), with `T = profit − s`. Both `T`s sum to zero over the
system. Throws if net output is negative anywhere, unless
`allow_negative = true` (inventories drawn down can make it negative, e.g. in
mining; the identities still hold, but that industry's subsystem is not a
quantity of output).
"""
function international_transfers(Z::AbstractMatrix, x::AbstractVector, L::AbstractVector, W::AbstractVector,
                                 profit::AbstractVector, origin::AbstractVector; allow_negative::Bool = false)
    n = length(x)
    length(W) == n && length(profit) == n || throw(DimensionMismatch("W and profit must have length n"))
    r = international_labor_values(Z, x, L, origin)
    act = findall(>(0), x)
    xa = Float64.(x[act])
    A = Matrix{Float64}(Z[act, act]) ./ xa'
    y = xa .- A * xa
    allow_negative || all(>=(-1e-9 * maximum(xa)), y) || throw(ArgumentError("negative net output"))
    F = lu(I - A')
    integ(q) = (F \ (Float64.(q[act]) ./ xa)) .* y
    Ls, Ws, Ps = integ(L), integ(W), integ(profit)
    o = origin[act]
    countries = r.countries
    melt = Dict(c => sum(W[act][o .== c] .+ profit[act][o .== c]) / sum(L[act][o .== c]) for c in countries)
    melt_common = sum(W[act] .+ profit[act]) / sum(L[act])
    # hours of each country in each subsystem: embodied per unit × net output
    Hc = r.embodied[:, act] .* y'
    s_own = vec(sum(Hc .* [melt[c] for c in countries]; dims = 1)) .- Ws
    s_common = melt_common .* Ls .- Ws
    full(v) = (u = fill(NaN, n); u[act] = v; u)
    return (y = full(y), L = full(Ls), W = full(Ws), profit = full(Ps), s_own = full(s_own),
            s_common = full(s_common), T_own = full(Ps .- s_own), T_common = full(Ps .- s_common),
            melt = melt, melt_common = melt_common, countries = countries, lambda = r.lambda,
            foreign = r.foreign)
end

# the industry that produces each type of asset, for `capital_by_producer`:
# buildings and structures by construction, machinery and equipment by
# manufacturing other than chemicals, cultivated assets by agriculture, R&D by
# professional and scientific services, software and databases by IT
# services, other intellectual property (originals, mineral exploration) by
# publishing and broadcasting
const ASSET_PRODUCERS = ["construction" => "F", "machinery" => "C_other", "cultivated" => "A",
                         "RD" => "M", "software" => "J62_J63", "other_IPP" => "J58-J60"]
# where a producer is not among the sections, its parent section
const _PRODUCER_PARENT = Dict("C_other" => "C", "C20" => "C", "J62_J63" => "J", "J58-J60" => "J", "J61" => "J")

"""
    capital_by_producer(data, assets; sections)

The composition of each sector's net capital stock by the industry that
produces it, the basis of the capital matrix `B` of `sraffian_transfers`.
`data` is a sectoral extract with `geo, section, year, capital_stock` (and
optionally `capital_IPP`), e.g. the output of `split_sections`; `assets` is
`data/eurostat_eu_assets.csv` (stocks by asset of each section or A64
industry). Each asset goes to its producer in `ASSET_PRODUCERS` (to the
parent section, e.g. `C` or `J`, if the producer is not among `sections`).

The shares come from the industry's own row of `assets`, or its parent
section's (`C_other` uses `C`). Where a country doesn't split intellectual
property into R&D and software, the median split of the same industry over
the countries and years that do is used (of every industry, if none does). Where `data` has `capital_IPP`,
the industry's own IPP share replaces the asset table's, and the other
shares are scaled to the rest; machinery takes any remainder (weapons
systems). These are assumptions: capital goods are treated as produced at
home, whatever their origin.

Returns a long DataFrame `geo, section, year, producer, share`, the shares
of each sector-year summing to 1; sector-years without asset data are
absent.
"""
function capital_by_producer(data::AbstractDataFrame, assets::AbstractDataFrame; sections)
    secs = String.(collect(sections))
    producer(p) = p in secs ? p : get(_PRODUCER_PARENT, p, p)
    for (_, p) in ASSET_PRODUCERS
        producer(p) in secs || throw(ArgumentError("the producer of an asset, $p, is not among the sections"))
    end
    num(v) = ismissing(v) ? missing : Float64(v)
    arow = Dict((String(r.geo), String(r.industry), Int(r.year)) => r for r in eachrow(assets))
    # median split of IPP into R&D and software, per industry
    split_med = Dict{String, Tuple{Float64, Float64}}()
    okall = .!ismissing.(assets.IPP) .& .!ismissing.(assets.RD) .& .!ismissing.(assets.software) .&
            (coalesce.(assets.IPP, 0.0) .> 0)
    any(okall) || throw(ArgumentError("no row of assets splits intellectual property into R&D and software"))
    split_all = (median(assets.RD[okall] ./ assets.IPP[okall]), median(assets.software[okall] ./ assets.IPP[okall]))
    for d in groupby(assets, :industry)
        ok = .!ismissing.(d.IPP) .& .!ismissing.(d.RD) .& .!ismissing.(d.software) .& (coalesce.(d.IPP, 0.0) .> 0)
        any(ok) && (split_med[String(d.industry[1])] = (median(d.RD[ok] ./ d.IPP[ok]), median(d.software[ok] ./ d.IPP[ok])))
    end
    has_ipp = "capital_IPP" in names(data)
    out = DataFrame(geo = String[], section = String[], year = Int[], producer = String[], share = Float64[])
    for r in eachrow(data)
        s = String(r.section)
        s in secs || continue
        g, y = String(r.geo), Int(r.year)
        code = s == "C_other" ? "C" : s
        a = get(arow, (g, code, y), nothing)
        (a === nothing || ismissing(a.total) || ismissing(a.construction) || ismissing(a.machinery) ||
         ismissing(a.IPP)) && (code = get(_PRODUCER_PARENT, s, s); a = get(arow, (g, code, y), nothing))
        (a === nothing || any(ismissing, (a.total, a.construction, a.machinery, a.IPP)) || !(a.total > 0)) && continue
        tot = Float64(a.total)
        sh = Dict("construction" => a.construction / tot, "cultivated" => coalesce(num(a.cultivated), 0.0) / tot)
        ipp = a.IPP / tot
        if has_ipp && !ismissing(r.capital_IPP) && !ismissing(r.capital_stock) && r.capital_stock > 0
            new = r.capital_IPP / r.capital_stock
            rest = 1 - ipp
            scale = rest > 0 ? (1 - new) / rest : 0.0
            sh["construction"] *= scale; sh["cultivated"] *= scale
            ipp = new
        end
        sh["machinery"] = 1 - ipp - sh["construction"] - sh["cultivated"]
        rd, sw = if !ismissing(a.RD) && !ismissing(a.software) && a.IPP > 0
            (a.RD / a.IPP, a.software / a.IPP)
        else
            get(split_med, code, get(split_med, get(_PRODUCER_PARENT, code, code), split_all))
        end
        sh["RD"] = ipp * rd; sh["software"] = ipp * sw; sh["other_IPP"] = ipp * max(0.0, 1 - rd - sw)
        total = sum(values(sh))
        for (asset, p) in ASSET_PRODUCERS
            v = max(sh[asset], 0.0) / max(total, eps())
            v > 0 && push!(out, (g, s, y, producer(p), v))
        end
    end
    return combine(groupby(out, [:geo, :section, :year, :producer]), :share => sum => :share)
end

"""
    sraffian_transfers(V, io, shares)

The Sraffian benchmark for the rent of `compute_value_transfers` (with
`capital = :K`): instead of valuing each sector's capital at market prices
and applying the average rate `r̄`, solve for prices of production in stock
form, `p = pA + r·pB + c` (`compute_production_prices_stock`), with `A` and
gross output `x` from `io_coefficients`, the capital matrix
`B[i, j] = share of capital good i in j's stock × K_j / x_j` (the stock of
the year before, as in `V`; `shares` from `capital_by_producer`, of the
year before), and `c` every cost of a sector other than its profit
(`1 − Σᵢ A[i, j] − Π_j/x_j`), so that market prices of one solve the same
equation with each sector's actual profit. The rate `r` is the one at which
net output `y = (I − A)x` is worth the same at both sets of prices
(`uniform_profit_rate`). Then

    rent_S = Π − r·K_p,  K_p = (pB)·x  (capital at prices of production),

and `Σ rent_S = 0` exactly, as for the simple rent. The two rents differ
only because capital goods are revalued at prices of production: a sector
whose capital goods are produced by sectors earning a rent (software,
say) has its capital, and so the profit it should earn, valued lower.

Country-years without a table or shares, or where the system fails a
check (spectral radius, negative net output, no positive rate), are listed
in `problems`. Returns `(data, problems)`: `geo, section, year, profit, K,
K_p, r, rbar, p, rent, rent_S, rent_K, rent_S_K` (`rent_S_K = 100·rent_S/K_p`)
and `geo, year, reason`.
"""
function sraffian_transfers(V::AbstractDataFrame, io::AbstractDataFrame, shares::AbstractDataFrame)
    for c in (:geo, :section, :year, :profit, :K, :rbar, :profit_star, :rent, :rent_K)
        string(c) in names(V) || throw(ArgumentError("V has no column $c (use compute_value_transfers)"))
    end
    all(isapprox.(V.profit_star, V.rbar .* V.K; rtol = 1e-9, atol = 1e-9)) ||
        throw(ArgumentError("sraffian_transfers needs V from compute_value_transfers with capital = :K"))
    sh = Dict{Tuple{String, String, Int}, Vector{Pair{String, Float64}}}()
    for r in eachrow(shares)
        push!(get!(sh, (String(r.geo), String(r.section), Int(r.year)), Pair{String, Float64}[]),
              String(r.producer) => Float64(r.share))
    end
    out = DataFrame(geo = String[], section = String[], year = Int[], profit = Float64[], K = Float64[],
                    K_p = Float64[], r = Float64[], rbar = Float64[], p = Float64[], rent = Float64[],
                    rent_S = Float64[], rent_K = Float64[], rent_S_K = Float64[])
    problems = DataFrame(geo = String[], year = Int[], reason = String[])
    for d in groupby(V, [:geo, :year]; sort = true)
        g, yr = String(d.geo[1]), Int(d.year[1])
        secs = String.(d.section)
        n = length(secs)
        c = io_coefficients(io, g, yr, secs)
        if c === nothing
            push!(problems, (g, yr, "no input-output table")); continue
        end
        A, x = c
        idx = Dict(s => i for (i, s) in enumerate(secs))
        if !all(s -> haskey(sh, (g, s, yr - 1)), secs)
            push!(problems, (g, yr, "no capital shares")); continue
        end
        B = zeros(n, n)
        for (j, s) in enumerate(secs), (p, v) in sh[(g, s, yr - 1)]
            haskey(idx, p) || throw(ArgumentError("producer $p is not among the sections of V"))
            B[idx[p], j] += v * d.K[j] / x[j]
        end
        Π = Float64.(d.profit)
        cost = 1 .- vec(sum(A; dims = 1)) .- Π ./ x
        y = x .- A * x
        if any(<(0), y)
            push!(problems, (g, yr, "negative net output")); continue
        end
        if !(maximum(abs, eigvals(A)) < 1)
            push!(problems, (g, yr, "spectral radius of A ≥ 1")); continue
        end
        sol = try
            uniform_profit_rate(A, B, cost, y)
        catch err
            err isa ErrorException || rethrow()
            push!(problems, (g, yr, err.msg)); continue
        end
        Kp = vec(sol.p' * B) .* x
        rS = Π .- sol.r .* Kp
        for i in 1:n
            push!(out, (g, secs[i], yr, Π[i], d.K[i], Kp[i], sol.r, d.rbar[i], sol.p[i], d.rent[i], rS[i],
                        d.rent_K[i], 100 * rS[i] / Kp[i]))
        end
    end
    return (data = out, problems = problems)
end
