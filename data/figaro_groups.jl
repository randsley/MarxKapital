# The industry groups of the value-transfer test and the mapping of FIGARO's
# industry codes to them, shared by data/build_figaro_domestic.jl and
# data/build_figaro_labor_values.jl.

# the groups of the test: NACE sections, with J split into its three A64
# industries and C into C20 and the rest; T and U have no rows in the extracts
const GROUPS = vcat(["A", "B", "C20", "C_other", "D", "E", "F", "G", "H", "I", "J58-J60", "J61", "J62_J63"],
                    ["K", "L", "M", "N", "O", "P", "Q", "R", "S", "T"])
"""The group of a FIGARO industry code (e.g. `C10-12` → `C_other`, `J62_63` → `J62_J63`), or `nothing`."""
function group(code)
    (startswith(code, "P3") || startswith(code, "P5")) && return nothing   # final-demand columns
    code == "C20" && return "C20"
    startswith(code, "C") && return "C_other"
    code in ("J58", "J59_60") && return "J58-J60"
    code == "J61" && return "J61"
    code == "J62_63" && return "J62_J63"
    s = string(code[1])
    s == "U" && return nothing
    return s in GROUPS ? s : nothing
end
# value-added and tax rows of FIGARO (origin DOM)
const VA_ROWS = ["D1", "B2A3G", "D21X31", "D29X39", "OP_RES", "OP_NRES"]
