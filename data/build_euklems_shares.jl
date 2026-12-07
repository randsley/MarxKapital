# ============================================================================
# Builds data/euklems_capital_shares.csv: the shares of the net capital stock
# of NACE section J held by its A64 industries (J58-J60, J61, J62_J63), and
# the share of section C held by C20, from EUKLEMS & INTANProd (Luiss Lab of
# European Economics), for the countries for which Eurostat publishes the
# capital stock of section J but not its split (Germany, Spain, Denmark).
#
#     julia --project=. data/build_euklems_shares.jl [output folder]
#
# Needs network. Only the shares are kept: data/build_eurostat_a64.jl applies
# them to Eurostat's own section stock, so capital levels stay Eurostat's.
# Writes euklems_capital_shares.csv and euklems_capital_shares_PROVENANCE.md
# next to this file, or into the folder given as the first argument.
# ============================================================================

using CSV, DataFrames, Dates, Downloads, Printf

# the capital accounts of the 2025 release (download page of the Luiss Lab)
const URL = "https://www.dropbox.com/s/sp2p4m86et66nfg/capital%20accounts.csv?dl=1"
const COUNTRIES = ["DE", "ES", "DK"]
# A64 industry (Eurostat code) => (KLEMS code, parent section)
const PARTS = ["J58-J60" => ("J58-J60", "J"), "J61" => ("J61", "J"), "J62_J63" => ("J62-J63", "J"),
               "C20" => ("C20", "C")]
const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]

function main()
    file = Downloads.download(URL)
    k = CSV.read(file, DataFrame; missingstring = ["NA", ""])
    k.nace_r2_code = String.(k.nace_r2_code); k.geo_code = String.(k.geo_code)
    # intellectual property products (ESA N117): R&D, software and databases, other IPP
    k.K_IPP = k.K_RD .+ k.K_Soft_DB .+ k.K_OIPP
    stock(g, c, y, col = :K_GFCF) = (r = k[(k.geo_code .== g) .& (k.nace_r2_code .== c) .& (k.year .== y), col];
                                     isempty(r) || ismissing(r[1]) ? nothing : Float64(r[1]))
    out = DataFrame(geo = String[], industry = String[], parent = String[], year = Int[], share = Float64[],
                    share_IPP = Union{Float64, Missing}[])
    for g in COUNTRIES, (ind, (kc, parent)) in PARTS, y in sort(unique(k.year))
        a, b = stock(g, kc, y), stock(g, parent, y)
        (a === nothing || b === nothing || b <= 0) && continue
        ai, bi = stock(g, kc, y, :K_IPP), stock(g, parent, y, :K_IPP)
        push!(out, (g, ind, parent, y, a / b, ai === nothing || bi === nothing || bi <= 0 ? missing : ai / bi))
    end
    # the J parts must exhaust J in every country-year kept
    for d in groupby(out[out.parent .== "J", :], [:geo, :year])
        nrow(d) == 3 && abs(sum(d.share) - 1) < 1e-6 ||
            error("$(d.geo[1]) $(d.year[1]): J's parts sum to $(sum(d.share))")
        any(ismissing, d.share_IPP) || abs(sum(d.share_IPP) - 1) < 1e-6 ||
            error("$(d.geo[1]) $(d.year[1]): J's IPP parts sum to $(sum(d.share_IPP))")
    end
    csv = joinpath(OUT_DIR, "euklems_capital_shares.csv")
    open(csv, "w") do io
        println(io, "geo,industry,parent,year,share,share_IPP")
        for r in eachrow(sort(out, [:geo, :parent, :industry, :year]))
            println(io, join((r.geo, r.industry, r.parent, r.year, @sprintf("%.6g", r.share),
                              ismissing(r.share_IPP) ? "" : @sprintf("%.6g", r.share_IPP)), ","))
        end
    end
    prov = joinpath(OUT_DIR, "euklems_capital_shares_PROVENANCE.md")
    cover = combine(groupby(out, [:geo, :industry]), :year => (y -> "$(minimum(y))–$(maximum(y))") => :years)
    open(prov, "w") do io
        print(io, """
        # Capital-stock shares from EUKLEMS & INTANProd: provenance

        > Source: EUKLEMS & INTANProd, 2025 release, Luiss Lab of European
        > Economics (https://euklems-intanprod-llee.luiss.it/), capital
        > accounts, downloaded $(Dates.today()). Methodology: Bontadini, F.,
        > Corrado, C., Haskel, J., Iommi, M. and Jona-Lasinio, C. (2023),
        > *EUKLEMS & INTANProd: industry productivity accounts with
        > intangibles. Sources of growth and productivity trends: methods and
        > main measurement challenges*, Luiss Lab of European Economics.

        The database asks to be cited whenever it is used; no other licence
        is stated. Only derived shares are kept here, not the source data.

        `euklems_capital_shares.csv` holds, for Germany, Spain and Denmark,
        the share of the net capital stock of NACE section J (current
        replacement cost, `K_GFCF`) held by each of its industries J58-J60
        (publishing, audiovisual and broadcasting), J61
        (telecommunications) and J62_J63 (IT and information services), and
        the share of section C held by C20 (chemicals), where KLEMS
        publishes them. `share_IPP` is the same share for the stock of
        intellectual property products alone (ESA N117: KLEMS's `K_RD +
        K_Soft_DB + K_OIPP`), empty where KLEMS doesn't publish it. Eurostat (`NAMA_10_NFA_ST`) publishes the capital
        stock of section J for these countries but not its split.
        `data/build_eurostat_a64.jl` multiplies the shares by Eurostat's own
        stock of the section, so capital levels in the A64 extract are
        always Eurostat's. Industry codes are Eurostat's (`J62_J63`, not
        KLEMS's `J62-J63`). Built by `data/build_euklems_shares.jl`.

        Where Eurostat publishes the split itself, KLEMS's shares reproduce
        it exactly in France, Belgium and Czechia and within about two
        points in the Netherlands, Portugal, Finland and Greece, but not in
        Sweden, Austria or Italy; Eurostat's own split is used there.

        | country | industry | years |
        |---|---|---|
        """)
        for r in eachrow(sort(cover, [:geo, :industry]))
            println(io, "| $(r.geo) | $(r.industry) | $(r.years) |")
        end
    end
    @info "wrote" csv prov rows = nrow(out)
end

main()
