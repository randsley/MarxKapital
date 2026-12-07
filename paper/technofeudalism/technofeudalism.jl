# ============================================================================
# The techno-feudalism test (working paper in paper/technofeudalism/): every
# specification of the value-transfer test, the investment check and the
# richer benchmarks, run on the static extracts of data/, so that no number in
# paper/technofeudalism/main.tex is typed by hand.
#
# Run with:  julia --project=. paper/technofeudalism/technofeudalism.jl
# No network access. Reads data/eurostat_eu_sectors.csv, eurostat_eu_a64.csv,
# ameco_eu27.csv, figaro_domestic.csv and eurostat_eu_assets.csv (the same as
# notebooks 15–18), and FIGARO's EU and world systems, figaro_labor_values.csv,
# figaro_world_labor_values.csv and figaro_world_embodied_hours.csv (notebook 19),
# with world_price_levels.csv, and the SEC accounts sec_firms.csv and
# sec_firm_names.csv (notebook 20).
# Writes, in paper/technofeudalism/figures/:
#   technofeudalism_stats.tex  \newcommand macros for every number in the text
#   table_robustness.tex       the specification grid
#   fig*.pdf                   the figures
# and paper/technofeudalism/results.csv, every specification's results in
# tidy form with the vintage of each extract.
# ============================================================================

ENV["GKSwstype"] = "100"
include(joinpath(@__DIR__, "..", "..", "src", "MarxKapital.jl"))
using Printf

const HERE = @__DIR__
const FIG = joinpath(HERE, "figures")
const DATA = joinpath(HERE, "..", "..", "data")
mkpath(FIG)

macros = Pair{String, String}[]
fmt(x; d = 1) = isnan(x) ? "--" : d == 0 ? string(round(Int, x)) : @sprintf("%.*f", d, x)
num(x; d = 1) = replace(fmt(x; d), "-" => "\\textminus{}")       # a minus sign in text
words(n) = n == 0 ? "none" : string(n)
record!(name, value) = (push!(macros, name => value); println("    \\$name = $value"))
vintage(file) = (m = match(r"extracted\s*\n?>?\s*(\d{4}-\d{2}-\d{2})", read(joinpath(DATA, file), String));
                 m === nothing ? (m2 = match(r"(\d{4}-\d{2}-\d{2})", read(joinpath(DATA, file), String));
                                  m2 === nothing ? "unknown" : m2.captures[1]) : m.captures[1])

eu     = CSV.read(joinpath(DATA, "eurostat_eu_sectors.csv"), DataFrame)
a64    = CSV.read(joinpath(DATA, "eurostat_eu_a64.csv"), DataFrame)
am     = CSV.read(joinpath(DATA, "ameco_eu27.csv"), DataFrame)
io     = CSV.read(joinpath(DATA, "figaro_domestic.csv"), DataFrame)
assets = CSV.read(joinpath(DATA, "eurostat_eu_assets.csv"), DataFrame)
VINTAGE = Dict("sectors" => vintage("eurostat_eu_sectors_PROVENANCE.md"), "industries" => vintage("eurostat_eu_a64_PROVENANCE.md"),
               "figaro" => vintage("figaro_domestic_PROVENANCE.md"), "assets" => vintage("eurostat_eu_assets_PROVENANCE.md"))
println("data vintages: ", VINTAGE)

const JIND = ["J58-J60", "J61", "J62_J63"]
const MARKET = setdiff(sort(String.(unique(eu.section))), NON_MARKET_SECTIONS)
const MK = sort(vcat(setdiff(MARKET, ["J"]), JIND))
const RECENT = 2010:2030
const GROUPS = ["primary" => ["J62_J63"], "extended" => ["J58-J60", "J62_J63"]]
req = [:GVA, :compensation, :CFC, :capital_stock, :capital_IPP, :hours, :hours_employees]
sp = split_sections(eu, a64; split = ["J" => JIND], require = req)
GEOS = sort(collect(keys(sp.years)))
record!("TFCountries", string(length(GEOS)))
record!("TFCountryList", join(GEOS, ", "))
record!("TFIndustries", string(length(MK)))

"""Rent of the industries `secs` taken together in country `g` over `years`, % of capital."""
function grk(P, g, secs, years)
    d = P[(P.geo .== g) .& in.(P.section, Ref(secs)) .& in.(P.year, Ref(years)), :]
    nrow(d) == 0 ? NaN : 100 * sum(d.rent) / sum(d.K)
end
slope(d, col) = (x = d.year .- mean(d.year); sum(x .* (d[!, col] .- mean(d[!, col]))) / sum(x .^ 2))

"""The outcomes of one specification for the platform group `secs`."""
function outcomes(V, secs)
    geos = sort(unique(V.geo))
    r = [grk(V, g, secs, RECENT) for g in geos]
    # rank of the group's rent among the industries (the group counted as one)
    others = setdiff(unique(V.section), secs)
    ranks = [begin
                 v = vcat(grk(V, g, secs, RECENT), [grk(V, g, [s], RECENT) for s in others])
                 count(>(v[1]), v[2:end]) + 1
             end for g in geos]
    # pooled trend since 2010 of the group's yearly rent, country effects
    Y = combine(groupby(V[in.(V.section, Ref(secs)) .& (V.year .>= first(RECENT)), :], [:geo, :year]),
                [:rent, :K] => ((a, b) -> 100sum(a) / sum(b)) => :rk)
    e = estimate_fe_ols(Y, Y.rk, Float64.(Y.year); effects = (:geo,))
    rising = count(g -> slope(Y[Y.geo .== g, :], :rk) > 0, geos)
    # persistence of the group's rows against the rest
    W = copy(V); W.grp = [s in secs ? "platform" : "other" for s in W.section]
    p = estimate_persistence_by_group(W, :rent_K, :grp)
    d = persistence_difference(p, "platform", "other")
    return (median = median(r), positive = count(>(0), r), n = length(geos), rank = median(ranks),
            slope = e.β[1], slope_se = e.se_cluster[1], rising = rising,
            rho = p.ρ[findfirst(==("platform"), p.groups)], drho = d.difference, drho_se = d.se)
end

# ----------------------------------------------------------------------------
# 1. The specification grid on the industry panel
# ----------------------------------------------------------------------------
println("\n1. specification grid")
grid = DataFrame(group = String[], profit = String[], capital = String[], self_employed = String[], finance = String[],
                 median_rent_K = Float64[], positive = Int[], countries = Int[], median_rank = Float64[],
                 slope = Float64[], slope_se = Float64[], rising = Int[], rho = Float64[], drho = Float64[],
                 drho_se = Float64[])
for pr in (:net, :gross), cap in (:K, :KV, :K_tangible), se in (:excluded, :imputed_hours), fin in ("in", "out")
    secs = fin == "in" ? MK : setdiff(MK, ["K"])
    V = compute_value_transfers(sp.data; sections = secs, profit = pr, capital = cap, self_employed = se)
    for (gname, gsecs) in GROUPS
        o = outcomes(V, gsecs)
        push!(grid, (gname, string(pr), string(cap), string(se), fin, o.median, o.positive, o.n, o.rank, o.slope,
                     o.slope_se, o.rising, o.rho, o.drho, o.drho_se))
    end
end
base = grid[(grid.group .== "primary") .& (grid.profit .== "net") .& (grid.capital .== "K") .&
            (grid.self_employed .== "excluded") .& (grid.finance .== "in"), :][1, :]
record!("TFBaseRent", num(base.median_rent_K))
record!("TFBasePositive", string(base.positive))
record!("TFBaseRank", fmt(base.median_rank))
record!("TFBaseSlope", num(base.slope; d = 2))
record!("TFBaseSlopeSe", fmt(base.slope_se; d = 2))
record!("TFBaseRising", string(base.rising))
record!("TFBaseRho", fmt(base.rho; d = 2))
record!("TFBaseDrho", num(base.drho; d = 2))
record!("TFBaseDrhoSe", fmt(base.drho_se; d = 2))
P = grid[grid.group .== "primary", :]
record!("TFSpecs", string(nrow(P)))
record!("TFRentMin", num(minimum(P.median_rent_K)))
record!("TFRentMax", num(maximum(P.median_rent_K)))
record!("TFSpecsPositiveMedian", string(count(>(0), P.median_rent_K)))
record!("TFSlopeMax", num(maximum(P.slope); d = 2))
record!("TFSpecsSlopeSig", words(count(P.slope .- 1.96 .* P.slope_se .> 0)))
record!("TFDrhoLowerMax", num(maximum(P.drho .- 1.96 .* P.drho_se); d = 2))   # largest lower 95% bound
record!("TFSpecsDrhoSig", words(count(P.drho .- 1.96 .* P.drho_se .> 0)))
for (lab, cap, se) in [("Tangible", "K_tangible", "excluded"), ("Imputed", "K", "imputed_hours"),
                        ("TangibleImputed", "K_tangible", "imputed_hours")]
    r = P[(P.profit .== "net") .& (P.capital .== cap) .& (P.self_employed .== se) .& (P.finance .== "in"), :][1, :]
    record!("TFRent$lab", num(r.median_rent_K))
    record!("TFPositive$lab", string(r.positive))
    record!("TFRank$lab", fmt(r.median_rank))
    record!("TFSlope$lab", num(r.slope; d = 2))
    record!("TFSlopeSe$lab", fmt(r.slope_se; d = 2))
end
e = grid[(grid.group .== "extended") .& (grid.profit .== "net") .& (grid.capital .== "K") .&
         (grid.self_employed .== "excluded") .& (grid.finance .== "in"), :][1, :]
record!("TFExtRent", num(e.median_rent_K))
record!("TFExtPositive", string(e.positive))

open(joinpath(FIG, "table_robustness.tex"), "w") do io
    println(io, "% Generated by paper/technofeudalism/technofeudalism.jl — do not edit by hand.")
    println(io, "\\begin{tabular}{llll rrr rr}")
    println(io, "\\toprule")
    println(io, "Profit & Capital & Self-employed & Finance & Rent & \$>0\$ & Rank & Trend (s.e.) & \$\\rho_{p}-\\rho_{o}\$ (s.e.) \\\\")
    println(io, "\\midrule")
    caplab = Dict("K" => "\$K\$", "KV" => "\$K+V\$", "K_tangible" => "tangible")
    for r in eachrow(P)
        @printf(io, "%s & %s & %s & %s & %s & %d/%d & %s & %s (%s) & %s (%s) \\\\\n", r.profit, caplab[r.capital],
                r.self_employed == "excluded" ? "excluded" : "imputed", r.finance, num(r.median_rent_K), r.positive,
                r.countries, fmt(r.median_rank), num(r.slope; d = 2), fmt(r.slope_se; d = 2), num(r.drho; d = 2),
                fmt(r.drho_se; d = 2))
    end
    println(io, "\\bottomrule")
    println(io, "\\end{tabular}")
end

# ----------------------------------------------------------------------------
# 2. Labour counted two ways (the transfer T), at the baseline
# ----------------------------------------------------------------------------
println("\n2. transfer T under the two counts of labour")
Vb = compute_value_transfers(sp.data; sections = MK)
Vw = compute_value_transfers(sp.data; sections = MK, labor = :wage_weighted)
tshare(V, g) = (d = V[(V.geo .== g) .& (V.section .== "J62_J63") .& (V.year .>= first(RECENT)), :]; sum(d.T) / sum(d.profit))
th = [tshare(Vb, g) for g in GEOS]; tw = [tshare(Vw, g) for g in GEOS]
record!("TFTHoursPositive", string(count(>(0), th)))
record!("TFTWagePositive", string(count(>(0), tw)))
record!("TFTHoursMedian", num(median(th); d = 2))
record!("TFTWageMedian", num(median(tw); d = 2))
c = check_value_transfers(Vb)
record!("TFIdentityMax", @sprintf("%.0e", max(c.T, c.rent, c.split)))

# ----------------------------------------------------------------------------
# 3. Section level: Ireland in and out
# ----------------------------------------------------------------------------
println("\n3. section J, Ireland in and out")
Vs = compute_value_transfers(eu; sections = MARKET)
SG = sort(unique(Vs.geo))
record!("TFSecCountries", string(length(SG)))
for (lab, gs) in [("WithIE", SG), ("WithoutIE", setdiff(SG, ["IE"]))]
    r = [grk(Vs, g, ["J"], RECENT) for g in gs]
    record!("TFSecRent$lab", num(median(r)))
    record!("TFSecPositive$lab", string(count(>(0), r)))
    local Ys = Vs[(Vs.section .== "J") .& (Vs.year .>= first(RECENT)) .& in.(Vs.geo, Ref(gs)), :]
    local es = estimate_fe_ols(Ys, Ys.rent_K, Float64.(Ys.year); effects = (:geo,))
    record!("TFSecSlope$lab", num(es.β[1]; d = 2))
    record!("TFSecSlopeSe$lab", fmt(es.se_cluster[1]; d = 2))
end
record!("TFSecRentIE", num(grk(Vs, "IE", ["J"], RECENT)))

# ----------------------------------------------------------------------------
# 4. Investment (H4)
# ----------------------------------------------------------------------------
println("\n4. investment")
R = compute_net_investment_ratio(am)
eu27 = R[R.country .== "European Union (27)", :]
val(d, y) = 100 * d.ratio[findfirst(==(y), d.year)]
record!("TFAmecoPre", num(mean([val(eu27, y) for y in 1995:2008])))
record!("TFAmecoTrough", num(minimum(100 .* eu27.ratio)))
record!("TFAmecoTroughYear", string(eu27.year[argmin(eu27.ratio)]))
record!("TFAmecoLate", num(mean([val(eu27, y) for y in 2015:2023])))
N = compute_net_investment(eu; sections = MARKET)
A = net_investment_by_country(N)
Y = 2000:2023
bal = sort([g for g in unique(A.geo) if all(y -> any((A.geo .== g) .& (A.year .== y)), Y)])
record!("TFInvCountries", string(length(bal)))
share(a, b) = 100 * sum(a) / sum(b)
E = combine(groupby(A[in.(A.geo, Ref(bal)) .& in.(A.year, Ref(Y)), :], :year),
            [:net_investment, :NVA] => share => :total, [:net_investment_IPP, :NVA] => share => :IPP,
            [:net_investment_tangible, :NVA] => share => :tangible, [:GFCF_IPP, :NVA] => share => :gross_IPP)
for (lab, yrs) in [("Early", 2000:2007), ("Late", 2015:2023)], c in (:total, :IPP, :tangible, :gross_IPP)
    record!("TFInv$(lab)$(replace(titlecase(string(c)), "_" => ""))", num(mean(E[in.(E.year, Ref(yrs)), c])))
end
d = dropmissing(N[in.(N.geo, Ref(bal)), :], :delta_IPP)
record!("TFDeltaIPP", fmt(median(d.delta_IPP); d = 2))
NJ = compute_net_investment(split_sections(eu, a64; split = ["J" => JIND], require = [:GVA, :CFC, :GFCF]).data; sections = JIND)
for (lab, yrs) in [("Early", 2000:2007), ("Late", 2015:2023)]
    D = dropmissing(NJ[in.(NJ.year, Ref(yrs)) .& (NJ.section .== "J62_J63"), :], [:net_investment, :NVA])
    record!("TFInvIT$lab", num(share(D.net_investment, D.NVA)))
end
VI0 = compute_value_transfers(sp.data; sections = MK)
NI0 = compute_net_investment(sp.data; sections = MK)
X = innerjoin(combine(groupby(VI0[VI0.year .>= first(RECENT), :], [:geo, :section]), [:rent, :K] => ((r, k) -> 100sum(r) / sum(k)) => :rent_K),
              combine(groupby(dropmissing(NI0[NI0.year .>= first(RECENT), :], [:net_investment, :NVA]), [:geo, :section]),
                      [:net_investment, :NVA] => share => :ni), on = [:geo, :section])
X.year .= first(RECENT)
e = estimate_fe_ols(X, X.ni, X.rent_K; effects = (:geo,))
record!("TFRentInvSlope", num(e.β[1]; d = 3))
record!("TFRentInvSe", fmt(e.se_cluster[1]; d = 3))
record!("TFRentInvN", string(nrow(X)))

p1 = plot(E.year, E.total; lw = 3, color = :black, label = "net investment, all assets", ylabel = "% of net value added",
          size = (700, 420), legend = :outertop, legendcolumns = 2, ylims = (-1, 8))
plot!(p1, E.year, E.tangible; lw = 2, label = "of which tangible")
plot!(p1, E.year, E.IPP; lw = 2, label = "of which intellectual property")
plot!(p1, E.year, E.gross_IPP; lw = 2, ls = :dash, label = "gross investment in intellectual property")
hline!(p1, [0]; color = :gray, lw = 0.5, label = "")
savefig(p1, joinpath(FIG, "fig2_investment.pdf"))
p2 = scatter(X.rent_K, X.ni; ms = 3, alpha = 0.5, label = "industry × country", xlabel = "rent, % of capital",
             ylabel = "net investment, % of net value added", xlims = (-60, 110), ylims = (-40, 60), size = (700, 380))
x = X[X.section .== "J62_J63", :]
scatter!(p2, x.rent_K, x.ni; ms = 5, color = :red, label = "IT and information services")
savefig(p2, joinpath(FIG, "fig3_rent_investment.pdf"))

# ----------------------------------------------------------------------------
# 5. Benchmarks: vertically integrated subsystems and prices of production
# ----------------------------------------------------------------------------
println("\n5. benchmarks")
MKC = sort(vcat(setdiff(MARKET, ["C", "J"]), JIND, ["C20", "C_other"]))
spc = split_sections(eu, a64; split = ["J" => JIND, "C" => ["C20", "C_other"]], require = req)
Vc = compute_value_transfers(spc.data; sections = MKC)
Vc = Vc[minimum(io.year) + 1 .<= Vc.year .<= maximum(io.year), :]
vi = vertically_integrate(Vc, io)
S = sraffian_transfers(Vc, io, capital_by_producer(spc.data, assets; sections = MKC))
record!("TFBenchCountries", string(length(unique(Vc.geo))))
record!("TFBenchFrom", string(minimum(Vc.year)))
record!("TFBenchTo", string(maximum(Vc.year)))
record!("TFBenchProblems", string(nrow(vi.problems) + nrow(S.problems)))
rk(P, g, s; rent = :rent, K = :K) = (d = P[(P.geo .== g) .& (P.section .== s), :]; 100 * sum(d[!, rent]) / sum(d[!, K]))
bg = sort(unique(Vc.geo))
T = DataFrame(section = MKC)
T.simple = [median([rk(Vc, g, s) for g in bg]) for s in MKC]
T.subsystem = [median([rk(vi.data, g, s) for g in bg]) for s in MKC]
T.sraffian = [median([rk(S.data, g, s; rent = :rent_S, K = :K_p) for g in bg]) for s in MKC]
rnk(v) = invperm(sortperm(v; rev = true))
record!("TFRankCorSub", fmt(cor(rnk(T.simple), rnk(T.subsystem)); d = 2))
record!("TFRankCorSraffa", fmt(cor(rnk(T.simple), rnk(T.sraffian)); d = 2))
j = T[T.section .== "J62_J63", :][1, :]
record!("TFBenchSimple", num(j.simple)); record!("TFBenchSub", num(j.subsystem)); record!("TFBenchSraffa", num(j.sraffian))
pj = median(S.data.p[(S.data.section .== "J62_J63")])
record!("TFPriceIT", fmt(100 * (1 / pj - 1); d = 0))
pk = median(S.data.p[(S.data.section .== "K")])
record!("TFPriceFinance", fmt(100 * (1 / pk - 1); d = 0))
rr = combine(groupby(S.data, [:geo, :year]), :r => first => :r, :rbar => first => :rbar)
record!("TFUniformRate", fmt(100 * median(rr.r)))
record!("TFAverageRate", fmt(100 * median(rr.rbar)))
same = count(g -> sign(rk(Vc, g, "J62_J63")) == sign(rk(vi.data, g, "J62_J63")) ==
                  sign(rk(S.data, g, "J62_J63"; rent = :rent_S, K = :K_p)), bg)
record!("TFBenchSameSign", string(same))
open(joinpath(FIG, "table_benchmarks.tex"), "w") do io
    println(io, "% Generated by paper/technofeudalism/technofeudalism.jl — do not edit by hand.")
    println(io, "\\begin{tabular}{lrrr}\n\\toprule\nIndustry & Simple & Subsystem & Sraffian \\\\\n\\midrule")
    for r in eachrow(sort(T, :simple; rev = true))
        @printf(io, "%s & %s & %s & %s \\\\\n", replace(r.section, "_" => "\\_"), num(r.simple), num(r.subsystem), num(r.sraffian))
    end
    println(io, "\\bottomrule\n\\end{tabular}")
end

# claims of the text: telecoms, IT services' intangible share, the year of the peak
tel = [grk(Vb, g, ["J61"], RECENT) for g in GEOS]
record!("TFTelecomNegative", string(count(<(0), tel)))
ipp = [begin
           d = sp.data[(sp.data.geo .== g) .& (sp.data.section .== "J62_J63") .& (sp.data.year .>= first(RECENT)), :]
           100 * sum(d.capital_IPP) / sum(d.capital_stock)
       end for g in GEOS]
record!("TFITIPPMin", fmt(minimum(ipp); d = 0))
record!("TFITIPPMax", fmt(maximum(ipp); d = 0))
yr = combine(groupby(Vb[Vb.section .== "J62_J63", :], :year), :rent_K => median => :m, :geo => length => :n)
for (lab, yrs) in [("Nineties", 1996:1999), ("PreCrisis", 2005:2007), ("Recent", 2018:2021)]
    local q = yr[in.(yr.year, Ref(yrs)), :]
    record!("TFRent$lab", num(mean(q.m)))
    record!("TFRent$(lab)Countries", string(minimum(q.n)))
end

# figure 1: J62_J63's rent over time in the large economies
p0 = plot(ylabel = "rent, % of capital", size = (700, 380), legend = :topright)
for g in intersect(["DE", "FR", "IT", "ES", "NL", "AT", "SE", "PT"], GEOS)
    local dg = sort(Vb[(Vb.geo .== g) .& (Vb.section .== "J62_J63") .& (Vb.year .>= 1996), :], :year)
    plot!(p0, dg.year, dg.rent_K; lw = 2, label = g)
end
hline!(p0, [0]; color = :black, lw = 0.5, label = "")
savefig(p0, joinpath(FIG, "fig1_rent_it.pdf"))

# ----------------------------------------------------------------------------
# 6. Labour embodied across borders: FIGARO's EU and world systems
# ----------------------------------------------------------------------------
println("\n6. labour embodied across borders")
FE = CSV.read(joinpath(DATA, "figaro_labor_values.csv"), DataFrame)
FW = CSV.read(joinpath(DATA, "figaro_world_labor_values.csv"), DataFrame)
VINTAGE["world"] = vintage("figaro_world_labor_values_PROVENANCE.md")
const XYEARS = 2015:maximum(FW.year)                 # the window both systems cover
const XIND = setdiff(unique(FE.section), ["T"])     # T (households as employers) has no profit
EUX = Set(unique(FE.geo))
NAME = Dict("A" => "agriculture", "B" => "mining", "C20" => "chemicals", "C_other" => "other manufacturing",
            "D" => "energy", "E" => "water and waste", "F" => "construction", "G" => "trade", "H" => "transport",
            "I" => "accommodation", "J58-J60" => "publishing and broadcasting", "J61" => "telecommunications",
            "J62_J63" => "IT and information services", "K" => "finance", "L" => "real estate",
            "M" => "professional services", "N" => "administrative services", "O" => "public administration",
            "P" => "education", "Q" => "health", "R" => "arts", "S" => "other services")
record!("TFFigCountries", string(length(EUX)))
record!("TFFigFrom", string(minimum(FE.year))); record!("TFFigTo", string(maximum(FE.year)))
record!("TFWorldAreas", string(length(unique(FW.geo))))
tim = Set(m.captures[1] for m in eachmatch(r"\| (\w+) \| OECD TiM", read(joinpath(DATA, "figaro_world_labor_values_PROVENANCE.md"), String)))
record!("TFTimCountries", string(length(tim)))
record!("TFWorldFrom", string(minimum(FW.year))); record!("TFWorldTo", string(maximum(FW.year)))
record!("TFXFrom", string(first(XYEARS))); record!("TFXTo", string(last(XYEARS)))
eur_h = combine(groupby(FE, [:geo, :year]), [:W, :profit, :hours] => ((w, p, h) -> sum(w .+ p) / sum(h)) => :melt)
FE = innerjoin(FE, eur_h, on = [:geo, :year])
RE = FE[in.(FE.year, Ref(XYEARS)), :]
RW = FW[in.(FW.year, Ref(XYEARS)), :]

# labour values: the share of IT services' hours worked in other EU countries, and outside the EU
L1 = combine(groupby(RE[in.(RE.section, Ref(XIND)), :], :section), :foreign_share => median => :f)
sort!(L1, :f; rev = true)
record!("TFForeignIT", num(100 * L1.f[L1.section .== "J62_J63"][1]))
record!("TFForeignITRank", string(findfirst(==("J62_J63"), L1.section)))
record!("TFForeignIndustries", string(nrow(L1)))
lw = innerjoin(RW[in.(RW.geo, Ref(EUX)) .& in.(RW.section, Ref(XIND)), [:geo, :section, :year, :lambda, :nonEU_share]],
               RE[:, [:geo, :section, :year, :lambda_eu]], on = [:geo, :section, :year])
L2 = combine(groupby(lw, :section), [:lambda, :lambda_eu] => ((a, b) -> 100 * median(a ./ b .- 1)) => :up,
             :nonEU_share => (v -> 100 * median(v)) => :out)
sort!(L2, :up)
record!("TFUpliftMin", num(L2.up[1])); record!("TFUpliftMinName", NAME[L2.section[1]])
record!("TFUpliftMax", num(L2.up[end])); record!("TFUpliftMaxName", NAME[L2.section[end]])
record!("TFUpliftIT", num(L2.up[L2.section .== "J62_J63"][1]))
record!("TFNonEUIT", num(L2.out[L2.section .== "J62_J63"][1]))
emb = CSV.read(joinpath(DATA, "figaro_world_embodied_hours.csv"), DataFrame)
de = emb[(emb.section .== "J62_J63") .& in.(emb.year, Ref(XYEARS)), :]
orig = Dict(c => sum(de[!, c]) for c in names(emb)[4:end] if !(c in EUX))
tot = sum(values(orig))
record!("TFNonEUITRest", num(100 * orig["WRL_REST"] / tot; d = 0))
record!("TFNonEUITIndia", num(100 * orig["IN"] / tot; d = 0))
record!("TFNonEUITChina", num(100 * orig["CN"] / tot; d = 0))

# transfers T = profit − s, % of gross profit, at each country's own MELT: direct hours and three subsystems
pshare(t, p) = 100 * sum(t) / sum(p)
RE.T_direct = RE.profit .- (RE.melt .* RE.hours .- RE.W)
RE.T_dom = RE.dom_profit .- RE.dom_s_own
RE.T_eu = RE.eu_profit .- RE.eu_s_own
RE.T_eucommon = RE.eu_profit .- RE.eu_s_common
RE.T_domcommon = RE.dom_profit .- RE.dom_s_common
RW.T_own = RW.profit_sub .- RW.s_own
RW.T_world = RW.profit_sub .- RW.s_common
RW.T_worldppp = RW.profit_sub_ppp .- RW.s_common_ppp
X1 = combine(groupby(RE[in.(RE.section, Ref(XIND)), :], [:geo, :section]),
             [:T_direct, :profit] => pshare => :direct, [:T_dom, :dom_profit] => pshare => :dom,
             [:T_eu, :eu_profit] => pshare => :eu, [:T_eucommon, :eu_profit] => pshare => :eucommon)
X2 = combine(groupby(RW[in.(RW.geo, Ref(EUX)) .& in.(RW.section, Ref(XIND)), :], [:geo, :section]),
             [:T_own, :profit_sub] => pshare => :world, [:T_world, :profit_sub] => pshare => :worldcommon,
             [:T_worldppp, :profit_sub_ppp] => pshare => :worldppp)
X = innerjoin(X1, X2, on = [:geo, :section])
xj = X[X.section .== "J62_J63", :]
for (lab, c) in [("Direct", :direct), ("Domestic", :dom), ("EU", :eu), ("World", :world),
                 ("EUMELT", :eucommon), ("WorldMELT", :worldcommon), ("WorldPPP", :worldppp)]
    record!("TFX$(lab)IT", num(median(xj[!, c])))
    record!("TFX$(lab)ITPositive", string(count(>(0), xj[!, c])))
end
rows = combine(groupby(X, :section), :eu => median => :eu, :world => median => :world)
record!("TFRankCorWorld", fmt(cor(rnk(rows.eu), rnk(rows.world)); d = 2))
record!("TFXCountries", string(nrow(xj)))

# one common MELT: the transfer of each country by place of work, against its value added per hour
C1 = combine(groupby(RE, :geo), [:W, :profit, :hours] => ((w, p, h) -> sum(w .+ p) / sum(h)) => :va_h,
             [:T_domcommon, :profit] => pshare => :place,
             [:T_eucommon, :T_domcommon, :profit] => ((a, b, p) -> 100 * (sum(a) - sum(b)) / sum(p)) => :regroup)
record!("TFCorPlace", num(cor(C1.va_h, C1.place); d = 2))
record!("TFCorRegroup", num(cor(C1.va_h, C1.regroup); d = 2))
# the same at purchasing-power parities: each area's euros over its price level (data/world_price_levels.csv)
PLV = CSV.read(joinpath(DATA, "world_price_levels.csv"), DataFrame)
VINTAGE["prices"] = vintage("world_price_levels_PROVENANCE.md")
RW2 = innerjoin(RW, PLV[:, [:geo, :year, :price_level]], on = [:geo, :year])
RW2.va = RW2.W .+ RW2.profit
RW2.va_ppp = RW2.va ./ RW2.price_level
RW2.profit_ppp = RW2.profit ./ RW2.price_level
mw = combine(groupby(RW2, :year), [:va, :hours] => ((v, h) -> sum(v) / sum(h)) => :mu,
             [:va_ppp, :hours] => ((v, h) -> sum(v) / sum(h)) => :mu_ppp)
record!("TFWorldMELT", num(1000 * median(mw.mu)))
record!("TFWorldMELTPPP", num(1000 * median(mw.mu_ppp)))
RW2 = innerjoin(RW2, mw, on = :year)
RW2.region = [g in EUX ? "EU" : g for g in RW2.geo]
P2 = combine(groupby(RW2, :region),
             [:va, :hours, :mu, :profit] => ((v, h, u, p) -> 100 * sum(v .- u .* h) / sum(p)) => :place,
             [:va_ppp, :hours, :mu_ppp, :profit_ppp] => ((v, h, u, p) -> 100 * sum(v .- u .* h) / sum(p)) => :place_ppp,
             [:va, :hours] => ((v, h) -> 1000 * sum(v) / sum(h)) => :va_h,
             [:va_ppp, :hours] => ((v, h) -> 1000 * sum(v) / sum(h)) => :va_h_ppp)
for (lab, g) in [("EU", "EU"), ("US", "US"), ("China", "CN"), ("India", "IN")]
    record!("TFPlace$lab", num(P2.place[P2.region .== g][1]))
    record!("TFPlace$(lab)PPP", num(P2.place_ppp[P2.region .== g][1]))
    record!("TFValueHour$lab", num(P2.va_h[P2.region .== g][1]))
end
record!("TFGapMarket", fmt(maximum(P2.va_h) / minimum(P2.va_h); d = 0))
record!("TFGapPPP", fmt(maximum(P2.va_h_ppp) / minimum(P2.va_h_ppp); d = 0))

# ----------------------------------------------------------------------------
# 7. Firms: US-listed firms' SEC accounts (notebook 20)
# ----------------------------------------------------------------------------
println("\n7. firms")
SD = CSV.read(joinpath(DATA, "sec_firms.csv"), DataFrame)
SN = CSV.read(joinpath(DATA, "sec_firm_names.csv"), DataFrame)
VINTAGE["sec"] = vintage("sec_firms_PROVENANCE.md")
FNAME = Dict(r.cik => r.name for r in eachrow(SN))
const FYEARS = 2010:maximum(SD.year)
const FMINK = 100.0
fpanel(cap) = (F = compute_firm_rents(SD; capital = cap); F = F[in.(F.year, Ref(FYEARS)) .& (F.K .>= FMINK), :];
               F.y = clamp.(F.rent_K, -100, 100); F)
Fo, Ft, Fr = fpanel(:operating), fpanel(:tangible), fpanel(:rd)
thousands(n) = (t = string(n); length(t) > 3 ? t[1:end-3] * "{,}" * t[end-2:end] : t)
record!("TFFirmCount", thousands(length(unique(Fo.cik))))
record!("TFFirmYears", thousands(nrow(Fo)))
record!("TFFirmFrom", string(first(FYEARS))); record!("TFFirmTo", string(last(FYEARS)))
record!("TFFirmOperatingShare", fmt(100 * mean(Fo.profit_source .== "operating"); d = 0))
FGROUPS = ["big5", "platforms", "software", "other"]
FLAB = Dict("big5" => "BigFive", "platforms" => "Platforms", "software" => "Software", "other" => "Other")
grent = Dict{Tuple{String, String}, Float64}()
for (lab, F) in (("Op", Fo), ("Tangible", Ft), ("RD", Fr))
    G = firm_group_rents(F)
    for g in FGROUPS
        grent[(g, lab)] = G.rent_K[G.group .== g][1]
        record!("TFFirm$(FLAB[g])$lab", num(grent[(g, lab)]))
    end
end
# the big five one by one
FIRMLAB = Dict(1652044 => "Alphabet", 1018724 => "Amazon", 320193 => "Apple", 1326801 => "Meta", 789019 => "Microsoft")
frent(F, c, yrs) = (d = F[(F.cik .== c) .& in.(F.year, Ref(yrs)), :]; 100 * sum(d.rent) / sum(d.K))
for (c, nm) in FIRMLAB
    record!("TFFirm$(nm)Rent", num(frent(Fo, c, FYEARS)))
end
record!("TFFirmMetaEarly", num(frent(Fo, 1326801, 2010:2014)))
record!("TFFirmMetaLate", num(frent(Fo, 1326801, 2020:last(FYEARS))))
# H2: trend by group, firm effects, clustered by firm
ftr = Dict{Tuple{String, String}, Any}()
for (lab, F) in (("Op", Fo), ("RD", Fr)), g in FGROUPS
    local P = F[F.group .== g, :]
    ftr[(g, lab)] = estimate_fe_ols(P, P.y, Float64.(P.year); effects = (:geo_section,))
end
record!("TFFirmTrendBigFive", num(ftr[("big5", "Op")].β[1]; d = 2))
record!("TFFirmTrendBigFiveSE", num(ftr[("big5", "Op")].se_cluster[1]; d = 2))
record!("TFFirmTrendBigFiveRD", num(ftr[("big5", "RD")].β[1]; d = 2))
record!("TFFirmTrendOther", num(ftr[("other", "Op")].β[1]; d = 2))
# H3: deviations (firm effects) and levels (Mueller)
fr = estimate_persistence_by_group(Fo, :y, :group)
frho(g) = fr.ρ[findfirst(==(g), fr.groups)]
record!("TFFirmRhoBigFive", fmt(frho("big5"); d = 2)); record!("TFFirmRhoOther", fmt(frho("other"); d = 2))
fd = persistence_difference(fr, "big5", "other")
record!("TFFirmRhoDiff", num(fd.difference; d = 2)); record!("TFFirmRhoDiffSE", fmt(fd.se; d = 2))
record!("TFFirmHalfLife", fmt(12 * half_life(frho("other")); d = 0))
FL = firm_long_run_rents(Fo, :y)
record!("TFFirmMuellerCount", thousands(nrow(FL)))
record!("TFFirmLongRunOther", num(median(filter(!isnan, FL.long_run[FL.group .== "other"]))))
for (c, nm) in FIRMLAB
    local x = FL[FL.cik .== c, :]
    record!("TFFirm$(nm)LongRun", num(x.long_run[1]; d = 0))
    record!("TFFirm$(nm)Top", fmt(100 * mean(FL.mean .>= x.mean[1]); d = 0))
end
toprank = [100 * mean(FL.mean .>= FL.mean[FL.cik .== c][1]) for c in keys(FIRMLAB) if c != 1018724]
record!("TFFirmTopMin", fmt(minimum(toprank); d = 0)); record!("TFFirmTopMax", fmt(maximum(toprank); d = 0))
# selection: the same choice among other firms
fplat = union(keys(BIG_FIVE), keys(OTHER_PLATFORMS))
fpool(c) = (P = Fo[in.(Fo.cik, Ref(c)), :]; 100 * sum(P.rent) / sum(P.K))
k10 = Fo[(Fo.year .== first(FYEARS)) .& .!in.(Fo.cik, Ref(fplat)), :]
kN = Fo[(Fo.year .== last(FYEARS)) .& .!in.(Fo.cik, Ref(fplat)), :]
record!("TFFirmWinnersTen", num(fpool(first(sort(kN, :profit; rev = true), 10).cik)))
record!("TFFirmWinnersTwentyFive", num(fpool(first(sort(kN, :profit; rev = true), 25).cik)))
record!("TFFirmGiants", num(fpool(first(sort(k10, :K; rev = true), 25).cik)))
record!("TFFirmWinnerNames", join((titlecase(lowercase(replace(FNAME[c], r",? (CORP|INC|CO|Co|Inc|Corp)\.?$" => ""))) for c in
                                   first(sort(kN, :profit; rev = true), 5).cik), ", "))
ka = Fo[Fo.year .== first(FYEARS), :]; ka.rank = invperm(sortperm(ka.K; rev = true))
for (c, nm) in FIRMLAB
    c in ka.cik && record!("TFFirm$(nm)RankTen", string(ka.rank[ka.cik .== c][1]))
end
# H4: net investment, % of capital
finv(F, g) = (P = F[(F.group .== g) .& .!ismissing.(F.net_inv), :]; 100 * sum(P.net_inv) / sum(P.K))
for (lab, F) in (("Op", Fo), ("RD", Fr)), g in ("big5", "other")
    record!("TFFirmInv$(FLAB[g])$lab", num(finv(F, g)))
end
FB = combine(groupby(Fo[.!ismissing.(Fo.net_inv), :], :cik), [:rent, :K] => ((r, k) -> 100 * sum(r) / sum(k)) => :rent,
             [:net_inv, :K] => ((n, k) -> 100 * sum(n) / sum(k)) => :inv, :year => length => :n)
FB = FB[FB.n .>= 5, :]
record!("TFFirmCorRentInv", num(cor(clamp.(FB.rent, -100, 100), clamp.(FB.inv, -100, 100)); d = 2))
open(joinpath(FIG, "table_firms.tex"), "w") do io
    println(io, "% Generated by paper/technofeudalism/technofeudalism.jl — do not edit by hand.")
    println(io, "\\begin{tabular}{lrrrrrr}\n\\toprule")
    println(io, " & & \\multicolumn{3}{c}{Rent, \\% of capital} & Trend & \\\\\n\\cmidrule(lr){3-5}")
    println(io, "Group & Firms & Operating & Tangible & R\\&D cap. & (s.e.) & \$\\rho\$ (s.e.) \\\\\n\\midrule")
    nm = Dict("big5" => "Big five", "platforms" => "Other platforms", "software" => "Software", "other" => "Other firms")
    for g in FGROUPS
        e = ftr[(g, "Op")]; k = findfirst(==(g), fr.groups)
        @printf(io, "%s & %d & %s & %s & %s & %s (%s) & %s (%s) \\\\\n", nm[g], length(unique(Fo.cik[Fo.group .== g])),
                num(grent[(g, "Op")]), num(grent[(g, "Tangible")]), num(grent[(g, "RD")]), num(e.β[1]; d = 2),
                fmt(e.se_cluster[1]; d = 2), fmt(fr.ρ[k]; d = 2), fmt(fr.se[k]; d = 2))
    end
    println(io, "\\bottomrule\n\\end{tabular}")
end

# ----------------------------------------------------------------------------
# outputs
# ----------------------------------------------------------------------------
for (k, v) in sort(collect(VINTAGE))
    record!("TFVintage$(titlecase(k))", v)
end
open(joinpath(FIG, "technofeudalism_stats.tex"), "w") do io
    println(io, "% Generated by paper/technofeudalism/technofeudalism.jl — do not edit by hand.")
    for (name, v) in macros
        println(io, "\\newcommand{\\$name}{$v}")
    end
end
grid.vintage_sectors .= VINTAGE["sectors"]; grid.vintage_a64 .= VINTAGE["industries"]
CSV.write(joinpath(HERE, "results.csv"), grid)
println("\nwrote ", length(macros), " macros, the robustness table, 3 figures and results.csv")
