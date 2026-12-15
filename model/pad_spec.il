; ==============================================================================
; Data Models (POJO / DTO equivalents via SKILL defstruct)
; ==============================================================================
defstruct( SMDPadSpec
    name        ; String: e.g. "SMD_150X60"
    padX        ; Float (mm): Copper X length
    padY        ; Float (mm): Copper Y width
    shape       ; Symbol: 'RECTANGLE or 'CIRCLE
)

defstruct( PTHPadSpec
    drillDia    ; Float (mm): Finished hole diameter
    ringOversize; Float (mm): Defaults to g_Rule_PTH_RingOversize (0.60 mm)
    genSquare   ; Boolean: t to generate Pin-1 square pad (s_<pad>h<drill>)
    genCircle   ; Boolean: t to generate circular pad (c_<pad>h<drill>)
)