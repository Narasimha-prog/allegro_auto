; ==============================================================================
; Utility Layer: Metric Unit Conversions & Rounding
; ==============================================================================

procedure( utilRound4(val)
    round(val * 10000.0) / 10000.0
)

procedure( utilToDesignUnits(mmVal)
    axlMKSConvert(utilRound4(mmVal) "mm")
)