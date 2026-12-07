# ============================================================================
# FIRM RENTS
# The firm-level techno-feudalism test on company accounts (data/sec_firms.csv,
# data/build_sec_firms.jl): each firm's operating profit against the profit it
# would earn at the average rate on its capital, with capital measured three
# ways (operating assets, tangible capital, R&D capitalised), and its net
# investment. The panel has the columns of the industry test (`geo` = the
# firm, `section`, `year`), so the persistence estimators of
# mobility_estimation.jl apply unchanged, clustered by firm.
# ============================================================================

"""SEC central index keys of the five largest platform firms."""
const BIG_FIVE = Dict(1652044 => "Alphabet", 1018724 => "Amazon", 320193 => "Apple",
                      1326801 => "Meta", 789019 => "Microsoft")

"""Other platform firms: marketplaces, streaming, payments, cloud software."""
const OTHER_PLATFORMS = Dict(1065280 => "Netflix", 1075531 => "Booking", 1543151 => "Uber",
                             1559720 => "Airbnb", 1633917 => "PayPal", 1065088 => "eBay",
                             1108524 => "Salesforce", 796343 => "Adobe", 1341439 => "Oracle")

"""
    rd_stock(rd; δ = 0.15, g = 0.10)

The stock of R&D capital by perpetual inventory, `Sₜ = (1−δ)Sₜ₋₁ + RDₜ`,
from the first year's `S₀ = RD₀/(g + δ)` (a steady state growing at `g`).
`rd` is one firm's yearly R&D expense in consecutive years; a missing value
counts as zero. Returns the end-of-year stocks.
"""
function rd_stock(rd::AbstractVector; δ::Real = 0.15, g::Real = 0.10)
    0 < δ < 1 || throw(ArgumentError("δ must be in (0, 1)"))
    g + δ > 0 || throw(ArgumentError("g + δ must be positive"))
    x = [ismissing(v) ? 0.0 : Float64(v) for v in rd]
    S = similar(x)
    for t in eachindex(x)
        S[t] = t == firstindex(x) ? x[t] / (g + δ) : (1 - δ) * S[t - 1] + x[t]
    end
    return S
end

"""
    firm_group(cik, sic)

The group of a firm in the test: `"big5"`, `"platforms"` (the other platform
firms of `OTHER_PLATFORMS`), `"software"` (SIC 7370–7379, computer
programming, data processing and related services, not a platform above) or
`"other"`.
"""
firm_group(cik::Integer, sic::Integer) =
    haskey(BIG_FIVE, cik) ? "big5" : haskey(OTHER_PLATFORMS, cik) ? "platforms" :
    7370 <= sic <= 7379 ? "software" : "other"

"""
    compute_firm_rents(raw; capital = :operating, rd_depreciation = 0.15, rd_growth = 0.10,
                       exclude_sic = 6000:6999, min_capital = 10.0)

Rents of firms against the average rate of profit, year by year, from a panel
with the columns of `data/sec_firms.csv` (`cik, sic, year, op_income, assets`
and as needed `pretax, interest,` `cash, securities_st, securities_lt, ppe, rd, capex, da`;
millions of dollars). Profit is operating income or, for a firm-year
without it, pre-tax income plus interest expense (`profit_source` says
which). Firms with SIC codes in `exclude_sic` (finance by
default) are left out.

Capital, at the end of the year before (`K`):
- `capital = :operating`: total assets less cash and securities, short- and
  long-term (a missing item counts as zero);
- `:tangible`: net property, plant and equipment;
- `:rd`: operating assets plus the R&D stock of `rd_stock`, and profit
  becomes operating income plus R&D less the stock's depreciation
  (`rd_depreciation`) — R&D treated as investment instead of a cost.

The average rate `r̄ₜ = ΣΠ/ΣK` is over every firm in the year with `K` of at
least `min_capital`; a firm-year below it is dropped. `rent = Π − r̄K`, so
`Σ rent = 0` in every year. Net investment `net_inv = capex − da`, and with
`:rd` also `+ rd − δ·Sₜ₋₁`; `net_inv_K = 100·net_inv/K` (missing where
capex or depreciation is); `net_inv_stock`, the change in net property,
plant and equipment over the year (acquisitions included, no depreciation
needed), and with `:rd` the same R&D term, and `net_inv_stock_K`.

Returns a long DataFrame, `geo` (the CIK as text), `section` (`"firm"`),
`year, cik, group, sic, profit, profit_source, K, rbar, rent, rent_K` (`100·rent/K`),
`r` (`100·profit/K`), `net_inv, net_inv_K, net_inv_stock, net_inv_stock_K`, one row per firm-year from the
second consecutive year of each firm.
"""
function compute_firm_rents(raw::AbstractDataFrame; capital::Symbol = :operating, rd_depreciation::Real = 0.15,
                            rd_growth::Real = 0.10, exclude_sic = 6000:6999, min_capital::Real = 10.0)
    capital in (:operating, :tangible, :rd) || throw(ArgumentError("capital must be :operating, :tangible or :rd"))
    need = capital == :tangible ? [:cik, :sic, :year, :op_income, :ppe] : [:cik, :sic, :year, :op_income, :assets]
    for c in need
        hasproperty(raw, c) || throw(ArgumentError("missing column $c"))
    end
    col(d, c) = hasproperty(d, c) ? d[!, c] : fill(missing, nrow(d))
    z(v) = coalesce(v, 0.0)
    D = raw[.!in.(raw.sic, Ref(exclude_sic)), :]
    out = DataFrame(geo = String[], section = String[], year = Int[], cik = Int[], group = String[], sic = Int[],
                    profit = Float64[], profit_source = String[], K = Float64[], net_inv = Union{Missing, Float64}[],
                    net_inv_stock = Union{Missing, Float64}[])
    for d in groupby(sort(D, [:cik, :year]), :cik)
        yrs = d.year
        cash = z.(col(d, :cash)) .+ z.(col(d, :securities_st)) .+ z.(col(d, :securities_lt))
        rd = col(d, :rd)
        Kend = capital == :tangible ? col(d, :ppe) : col(d, :assets) .- cash
        # operating income, or where a firm does not report it, pre-tax income plus interest paid (EBIT)
        ebit = col(d, :pretax) .+ z.(col(d, :interest))
        profit = Vector{Union{Missing, Float64}}(coalesce.(d.op_income, ebit))
        source = [ismissing(d.op_income[t]) ? (ismissing(ebit[t]) ? "" : "ebit") : "operating" for t in 1:nrow(d)]
        S = fill(0.0, nrow(d))
        if capital == :rd
            # the R&D stock restarts after a gap in the years
            start = 1
            for t in 1:nrow(d)
                if t == nrow(d) || yrs[t + 1] != yrs[t] + 1
                    S[start:t] = rd_stock(rd[start:t]; δ = rd_depreciation, g = rd_growth)
                    start = t + 1
                end
            end
            Kend = Kend .+ S
        end
        inv = col(d, :capex) .- col(d, :da)
        ppe = col(d, :ppe)
        for t in 2:nrow(d)
            yrs[t] == yrs[t - 1] + 1 || continue
            K = Kend[t - 1]
            (ismissing(K) || ismissing(profit[t]) || K < min_capital) && continue
            p, ni, ns = profit[t], inv[t], ppe[t] - ppe[t - 1]
            if capital == :rd
                rdnet = z(rd[t]) - rd_depreciation * S[t - 1]
                p += rdnet
                ni = ismissing(ni) ? missing : ni + rdnet
                ns = ismissing(ns) ? missing : ns + rdnet
            end
            push!(out, (string(d.cik[t]), "firm", yrs[t], d.cik[t], firm_group(d.cik[t], d.sic[t]), d.sic[t], p, source[t], K, ni, ns))
        end
    end
    rb = combine(groupby(out, :year), [:profit, :K] => ((p, k) -> sum(p) / sum(k)) => :rbar)
    out = leftjoin(out, rb, on = :year)
    sort!(out, [:cik, :year])
    out.rent = out.profit .- out.rbar .* out.K
    out.rent_K = 100 .* out.rent ./ out.K
    out.r = 100 .* out.profit ./ out.K
    out.net_inv_K = 100 .* out.net_inv ./ out.K
    out.net_inv_stock_K = 100 .* out.net_inv_stock ./ out.K
    return out
end

"""
    firm_group_rents(F; years = nothing)

Each group's rent over the years `years` (all by default), pooled over its
firms: `100·Σrent/ΣK`, with the number of firms, the number with a positive
pooled rent, and the median firm's.
"""
function firm_group_rents(F::AbstractDataFrame; years = nothing)
    G = years === nothing ? F : F[in.(F.year, Ref(years)), :]
    byfirm = combine(groupby(G, [:group, :cik]), [:rent, :K] => ((r, k) -> 100 * sum(r) / sum(k)) => :rent_K)
    pooled = combine(groupby(G, :group), [:rent, :K] => ((r, k) -> 100 * sum(r) / sum(k)) => :rent_K)
    per = combine(groupby(byfirm, :group), :cik => length => :firms, :rent_K => (v -> count(>(0), v)) => :positive,
                  :rent_K => median => :median_firm)
    return sort(innerjoin(pooled, per, on = :group), :rent_K; rev = true)
end

"""
    firm_long_run_rents(F, col = :rent_K; min_pairs = 10)

Mueller's persistence-of-profits regression firm by firm: `yₜ = α + λyₜ₋₁`
on each firm's consecutive years of `col`, for firms with at least
`min_pairs` pairs. The long-run (permanent) rent is `α/(1 − λ)`, `NaN` where
`|1 − λ| < 0.05`. Returns `cik, group, n, λ, long_run, mean` (the mean of
`col` over the firm's years).
"""
function firm_long_run_rents(F::AbstractDataFrame, col::Symbol = :rent_K; min_pairs::Integer = 10)
    out = DataFrame(cik = Int[], group = String[], n = Int[], λ = Float64[], long_run = Float64[], mean = Float64[])
    for d in groupby(sort(F, [:cik, :year]), :cik)
        k = [t for t in 2:nrow(d) if d.year[t] == d.year[t - 1] + 1]
        length(k) >= min_pairs || continue
        X = hcat(ones(length(k)), d[k .- 1, col])
        α, λ = X \ d[k, col]
        push!(out, (d.cik[1], d.group[1], length(k), λ, abs(1 - λ) < 0.05 ? NaN : α / (1 - λ), mean(d[!, col])))
    end
    return out
end
