; ==============================================================================
; Utility Layer: Standardized Metric Naming Helpers
; Converts 1.40 -> "1p4", 0.80 -> "0p8" (strips trailing zeros cleanly)
; ==============================================================================

procedure( utilFormatMetricToken(val)
    let( (rawStr parts intPart decPart)
        sprintf(rawStr "%.3f" utilRound4(val))
        parts   = parseString(rawStr ".")
        intPart = nth(0 parts)
        decPart = nth(1 parts)

        ; Strip trailing zeros from decimal part
        while( strlen(decPart) > 0 && substring(decPart strlen(decPart) 1) == "0"
            decPart = substring(decPart 1 strlen(decPart) - 1)
        )

        if( strlen(decPart) > 0 then
            strcat(intPart "p" decPart)
        else
            intPart
        )
    )
)

procedure( utilBuildPTHName(prefixChar padDia drillDia)
    sprintf(nil "%s_%sh%s"
        prefixChar
        utilFormatMetricToken(padDia)
        utilFormatMetricToken(drillDia)
    )
)