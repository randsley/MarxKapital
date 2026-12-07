# ============================================================================
# Builds data/figaro_world_labor_values.csv and
# data/figaro_world_embodied_hours.csv: labour values and value transfers
# over FIGARO's whole world table (the EU, 22 other countries and the rest
# of the world × the 23 groups of the value-transfer test), so that the
# inputs the EU buys from outside it carry labour too.
#
#     julia --project=. data/build_figaro_world_labor_values.jl [output folder]
#
# Hours worked, by source:
#   - EU countries: Eurostat (NAMA_10_A64_E), as in build_figaro_labor_values.jl;
#   - the 18 other countries the OECD covers: persons employed by industry from
#     the OECD's Trade in Employment database (TiM, 2025 edition, EMPN), times
#     the ILO's modelled mean weekly hours per employed person × 52;
#   - Albania, Montenegro, North Macedonia, Serbia: the ILO's modelled
#     employment by ISIC section, times the same hours;
#   - the rest of the world: the ILO's world employment by section less every
#     FIGARO country's, at the rest of the world's hours per person (world
#     total weekly hours less the FIGARO countries', over its employment).
# Hours per person are the same in every industry of a country (assumption).
# Industries below a section (C20, J's three) missing from a source are split
# from the section by output. TiM ends in 2022, so the system covers
# 2010–2022.
#
# Needs network the first time (the FIGARO cache of figaro_common.jl, the
# OECD and ILO APIs). Writes the two CSVs and
# figaro_world_labor_values_PROVENANCE.md next to this file, or into the
# folder given as the first argument.
# ============================================================================

include(joinpath(@__DIR__, "..", "src", "MarxKapital.jl"))
include(joinpath(@__DIR__, "figaro_common.jl"))
using Printf

const OUT_DIR = isempty(ARGS) ? (@__DIR__) : ARGS[1]
const YEARS = 2010:2022
const TIM = ["AR", "AU", "BR", "CA", "CH", "CN", "ID", "IN", "JP", "KR", "MX", "NO", "RU", "SA", "TR", "UK", "US", "ZA"]
const BALKANS = ["AL", "ME", "MK", "RS"]
const WORLD = vcat(EU27, TIM, BALKANS, ["WRL_REST"])
const S = FigaroSystem(WORLD)
const ISO3 = Dict("AT" => "AUT", "BE" => "BEL", "BG" => "BGR", "CY" => "CYP", "CZ" => "CZE", "DE" => "DEU",
                  "DK" => "DNK", "EE" => "EST", "EL" => "GRC", "ES" => "ESP", "FI" => "FIN", "FR" => "FRA",
                  "HR" => "HRV", "HU" => "HUN", "IE" => "IRL", "IT" => "ITA", "LT" => "LTU", "LU" => "LUX",
                  "LV" => "LVA", "MT" => "MLT", "NL" => "NLD", "PL" => "POL", "PT" => "PRT", "RO" => "ROU",
                  "SE" => "SWE", "SI" => "SVN", "SK" => "SVK", "AR" => "ARG", "AU" => "AUS", "BR" => "BRA",
                  "CA" => "CAN", "CH" => "CHE", "CN" => "CHN", "ID" => "IDN", "IN" => "IND", "JP" => "JPN",
                  "KR" => "KOR", "MX" => "MEX", "NO" => "NOR", "RU" => "RUS", "SA" => "SAU", "TR" => "TUR",
                  "UK" => "GBR", "US" => "USA", "ZA" => "ZAF", "AL" => "ALB", "ME" => "MNE", "MK" => "MKD",
                  "RS" => "SRB")
# the groups of the test from TiM's industries and the ILO's sections
const TIM_CODE = Dict("J58-J60" => "J58T60", "J62_J63" => "J62_63")
const SECTIONS = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T"]
const CHILDREN = Dict("C" => ["C20", "C_other"], "J" => ["J58-J60", "J61", "J62_J63"])
parent(g) = g in ("C20", "C_other") ? "C" : startswith(g, "J") ? "J" : g

function sdmx_csv(url; accept)
    resp = HTTP.get(url, ["Accept" => accept, "Accept-Encoding" => "identity"]; readtimeout = 900, retry = true,
                    retries = 3)
    return CSV.read(resp.body, DataFrame; types = Dict(:OBS_VALUE => Float64), stringtype = String)
end
ilo(flow, key) = sdmx_csv("https://sdmx.ilo.org/rest/data/ILO,$flow,1.0/$key?startPeriod=$(first(YEARS))&endPeriod=$(last(YEARS))";
                          accept = "application/vnd.sdmx.data+csv;version=1.0.0")

const TIM_CACHE = joinpath(homedir(), ".cache", "marxkapital", "oecd", "tim_empn_2025.csv")
const TIM_KEY = "EMPN.$(join((ISO3[c] for c in TIM), "+"))....A?startPeriod=$(first(YEARS))&endPeriod=$(last(YEARS))"

"""TiM's employment for the OECD countries of FIGARO: from the cache, or downloaded into it."""
function tim_employment()
    if !isfile(TIM_CACHE)
        mkpath(dirname(TIM_CACHE))
        url = "https://sdmx.oecd.org/public/rest/data/OECD.STI.PIE,DSD_TIM_2025@DF_TIM_2025,/$TIM_KEY&format=csvfile"
        try
            write(TIM_CACHE, HTTP.get(url, ["Accept-Encoding" => "identity"]; readtimeout = 900, retry = true).body)
        catch err
            error("""the OECD API refused the request ($(sprint(showerror, err; context = :limit => true)[1:min(end, 120)])…).
                  It blocks some automated clients: open this URL in a browser and save the CSV as
                  $TIM_CACHE
                  $url
                  (or set WORLD_EMPLOYMENT=ilo for a trial with the ILO's sections everywhere).""")
        end
    end
    return CSV.read(TIM_CACHE, DataFrame; types = Dict(:OBS_VALUE => Float64), stringtype = String)
end

"""Persons employed (thousand) by country, code and year: TiM for the OECD's countries, ILO sections for the rest."""
function employment()
    tim = get(ENV, "WORLD_EMPLOYMENT", "") == "ilo" ? DataFrame(REF_AREA = String[], ACTIVITY = String[],
                                                                TIME_PERIOD = Int[], OBS_VALUE = Float64[],
                                                                UNIT_MULT = Int[]) : tim_employment()
    back = Dict(v => k for (k, v) in ISO3)
    E = Dict{Tuple{String, String, Int}, Float64}()
    for r in eachrow(dropmissing(tim, :OBS_VALUE))
        E[(back[r.REF_AREA], String(r.ACTIVITY), Int(r.TIME_PERIOD))] = r.OBS_VALUE * 10.0^(r.UNIT_MULT - 3)
    end
    areas = vcat([ISO3[c] for c in vcat(EU27, TIM, BALKANS)], ["X01"])
    emp = ilo("DF_EMP_2EMP_SEX_ECO_NB", "$(join(areas, "+")).A..SEX_T.")
    emp = dropmissing(emp[startswith.(emp.ECO, "ECO_ISIC4_"), :], :OBS_VALUE)
    I = Dict((String(r.REF_AREA), replace(String(r.ECO), "ECO_ISIC4_" => ""), Int(r.TIME_PERIOD)) => r.OBS_VALUE
             for r in eachrow(emp))
    return E, I
end

"""Annual hours per employed person by FIGARO country and year (ILO), and the rest of the world's."""
function hours_per_person(I)
    how = dropmissing(ilo("DF_HOW_2EMP_SEX_NB", ".A..SEX_T"), :OBS_VALUE)
    tot = dropmissing(ilo("DF_HOW_2TOT_SEX_NB", ".A..SEX_T"), :OBS_VALUE)
    H = Dict((String(r.REF_AREA), Int(r.TIME_PERIOD)) => 52 * r.OBS_VALUE for r in eachrow(how))
    T = Dict((String(r.REF_AREA), Int(r.TIME_PERIOD)) => r.OBS_VALUE for r in eachrow(tot))   # thousand hours a week
    out = Dict{Tuple{String, Int}, Float64}()
    for y in YEARS
        for c in vcat(TIM, BALKANS)
            out[(c, y)] = H[(ISO3[c], y)]
        end
        figs = [ISO3[c] for c in vcat(EU27, TIM, BALKANS)]
        hw = T[("X01", y)] - sum(T[(a, y)] for a in figs)
        ew = I[("X01", "TOTAL", y)] - sum(I[(a, "TOTAL", y)] for a in figs)
        out[("WRL_REST", y)] = 52 * hw / ew
    end
    return out
end

function main()
    T = read_table(S)
    filter!(kv -> first(kv) in YEARS, T)
    Heu, imputed = eu_hours(T, S)
    E, I = employment()
    hpp = hours_per_person(I)
    figs = [ISO3[c] for c in vcat(EU27, TIM, BALKANS)]
    source = Dict{Tuple{String, String}, String}()
    rows = DataFrame(geo = String[], section = String[], year = Int[], output = Float64[], hours = Float64[],
                     lambda = Float64[], foreign_share = Float64[], nonEU_share = Float64[], y = Float64[],
                     W = Float64[], profit = Float64[], L_sub = Float64[], W_sub = Float64[],
                     profit_sub = Float64[], s_own = Float64[], s_common = Float64[])
    emb = Vector{Vector{String}}()
    origin = repeat(WORLD; inner = NG)
    for y in sort(collect(keys(T)))
        Z, leak, va, wages, surplus = T[y]
        x = system_output(T, y)
        h = copy(Heu[y])                                    # thousand hours; NaN outside the EU
        xi(c, g) = x[idx(S, c, g)]
        # persons by group for one non-EU country, from a lookup of section/industry codes
        # persons by group for one non-EU area: a section from the area's source, else the ILO's;
        # an industry below a section from the source, else the section's remainder split by output
        function fill_country!(c, persons, src)
            function section(code)
                v = persons(code)
                v !== missing && return v, src
                c == "WRL_REST" && return missing, ""
                return get(I, (ISO3[c], code, y), missing), "ILO section"
            end
            for g in GROUPS
                if parent(g) == g
                    v, from = section(g)
                else
                    v, from = persons(g), src
                    if v === missing
                        p, pfrom = section(parent(g))
                        sib = CHILDREN[parent(g)]
                        known = Dict(k => persons(k) for k in sib)
                        rest = p === missing ? missing : p - sum(w for w in values(known) if w !== missing; init = 0.0)
                        miss = [k for k in sib if known[k] === missing]
                        s = sum(xi(c, k) for k in miss; init = 0.0)
                        v = rest === missing ? missing : (s > 0 ? max(rest, 0.0) * xi(c, g) / s : 0.0)
                        from = "$pfrom, $(parent(g)) split by output"
                    end
                end
                v === missing && error("no employment for $c $g $y")
                source[(c, g)] = from
                h[idx(S, c, g)] = v * hpp[(c, y)]
            end
        end
        for c in TIM
            tim(g) = g == "C_other" ? (a = get(E, (c, "C", y), missing); b = get(E, (c, "C20", y), missing);
                                       a === missing || b === missing ? missing : a - b) :
                     get(E, (c, get(TIM_CODE, g, g), y), missing)
            fill_country!(c, tim, "OECD TiM")
        end
        for c in BALKANS
            fill_country!(c, g -> missing, "ILO section")
        end
        # the rest of the world: ILO world less every FIGARO country, section by section
        row(g) = parent(g) == g ? (I[("X01", g, y)] - sum(get(I, (a, g, y), 0.0) for a in figs)) : missing
        fill_country!("WRL_REST", row, "ILO world less FIGARO countries")
        any(isnan, h) && error("hours missing in $y")
        r = international_labor_values(Z, x, h, origin)
        t = international_transfers(Z, x, h, wages, surplus, origin; allow_negative = true)
        eu = in.(r.countries, Ref(Set(EU27)))
        for c in WORLD, g in GROUPS
            i = idx(S, c, g)
            x[i] > 0 || continue
            nonEU = sum(r.embodied[.!eu, i]) / r.lambda[i]
            push!(rows, (c, g, y, x[i], h[i], r.lambda[i], r.foreign[i], nonEU, t.y[i], wages[i], surplus[i],
                         t.L[i], t.W[i], t.profit[i], t.s_own[i], t.s_common[i]))
            c in EU27 && push!(emb, vcat(c, g, string(y), [@sprintf("%.6g", r.embodied[k, i]) for k in eachindex(r.countries)]))
        end
        @info "solved" y rho = round(r.rho; digits = 3) sumT = (sum(filter(!isnan, t.T_own)), sum(filter(!isnan, t.T_common)))
    end

    f6(v) = @sprintf("%.6g", v)
    csv = joinpath(OUT_DIR, "figaro_world_labor_values.csv")
    open(csv, "w") do io
        println(io, join(names(rows), ","))
        for r in eachrow(rows)
            println(io, join([r.geo, r.section, r.year, (f6(r[c]) for c in names(rows)[4:end])...], ","))
        end
    end
    csv2 = joinpath(OUT_DIR, "figaro_world_embodied_hours.csv")
    open(csv2, "w") do io
        println(io, join(vcat("geo", "section", "year", sort(WORLD)), ","))
        foreach(r -> println(io, join(r, ",")), emb)
    end
    src = sort(combine(groupby(DataFrame(geo = [k[1] for k in keys(source)], group = [k[2] for k in keys(source)],
                                         source = collect(values(source))), [:geo, :source]),
                       :group => (g -> join(sort(g), " ")) => :groups), [:geo, :source])
    prov = joinpath(OUT_DIR, "figaro_world_labor_values_PROVENANCE.md")
    open(prov, "w") do io
        print(io, """
        # Labour values over FIGARO's world table: provenance

        > Sources: Eurostat, EU inter-country input-output tables at basic
        > prices, industry by industry (FIGARO; `$(join(FLOWS, "`, `"))`) and
        > hours worked (`NAMA_10_A64_E`); OECD, Trade in Employment (TiM),
        > 2025 edition (`DSD_TIM_2025@DF_TIM_2025`, `EMPN`); ILO, modelled
        > estimates (`DF_EMP_2EMP_SEX_ECO_NB`, `DF_HOW_2EMP_SEX_NB`,
        > `DF_HOW_2TOT_SEX_NB`). Extracted $(Dates.today()) from the
        > institutions' SDMX APIs.

        Eurostat data are licensed CC BY 4.0 (Decision 2011/833/EU), OECD
        data under the OECD's terms (CC BY 4.0), ILO data under the ILO's
        terms of use (CC BY 4.0): credit the sources and indicate changes.
        The changes are listed below. The FIGARO table itself is not
        redistributed: only results derived from it.

        Built by `data/build_figaro_world_labor_values.jl`. The system is
        FIGARO's whole table, $(length(WORLD)) areas (the 27 EU countries,
        $(join(vcat(TIM, BALKANS), ", ")) and the rest of the world,
        `WRL_REST`) × the 23 groups of the test, $(first(YEARS))–$(last(YEARS))
        (the OECD's employment ends in $(last(YEARS))).

        Hours worked (thousand): the EU's from Eurostat, with the
        imputations of `figaro_labor_values_PROVENANCE.md`; elsewhere,
        persons employed times the ILO's modelled mean weekly hours per
        employed person × 52, the same in every industry of a country (an
        assumption). Persons employed come from the OECD's TiM for its
        countries; from the ILO's modelled employment by ISIC section for
        the Western Balkans; and, for the rest of the world, from the ILO's
        world employment by section less every FIGARO country's, at the rest
        of the world's hours per person (world total weekly hours less the
        FIGARO countries', over its employment). C20 and J's three
        industries, where a source has no figure, are split from the section
        by output; a section a source lacks comes from the ILO.

        `figaro_world_labor_values.csv`, by area (`geo`), group (`section`)
        and year: `output` (million euros), `hours` (thousand), `lambda`
        (thousand hours per million euros, with the labour of every area),
        `foreign_share` (the share of `lambda` worked in other areas),
        `nonEU_share` (worked outside the EU), net output `y`, FIGARO's
        compensation `W` and gross operating surplus and mixed income
        `profit`, and the group's vertically integrated subsystem over the
        world (`L_sub`, `W_sub`, `profit_sub`, `s_own` at the MELT of the area
        where each hour is worked, `s_common` at the world's;
        `international_transfers`). `figaro_world_embodied_hours.csv` splits
        `lambda` by the area where the hours were worked, for the EU's rows.
        Values are stored to six significant figures.

        Sources of persons employed, by area:

        | area | source | groups |
        |---|---|---|
        """)
        for r in eachrow(src)
            r.geo in EU27 && continue
            println(io, "| $(r.geo) | $(r.source) | $(r.groups) |")
        end
    end
    @info "wrote" csv csv2 prov rows = nrow(rows)
end

main()
