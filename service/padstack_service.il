; ==============================================================================
; Service Layer: Padstack Generation Engine
; Equivalent to Spring @Service (PadstackService.java)
; Consumes DTO structs (SMDPadSpec, PTHPadSpec) and writes .pad files
; ==============================================================================

; ------------------------------------------------------------------------------
; Internal Helper: Saves padstack from Allegro memory to output/padstacks/
; ------------------------------------------------------------------------------
procedure( svcSavePadstackToOutput(padName summaryText)
    let( (targetPath logPath)
        targetPath = strcat(g_Out_PadDir "/" padName ".pad")
        logPath    = strcat(g_Out_LogDir "/build.log")

        if( axlPadstackToDisk(padName targetPath) then
            printf("[SERVICE] Saved: %s (%s)\n" targetPath summaryText)
            repoAppendLog(logPath sprintf(nil "PASS | %s | %s" padName summaryText))
            t
        else
            printf("[SERVICE ERROR] Created %s in memory, failed writing %s\n" padName targetPath)
            repoAppendLog(logPath sprintf(nil "FAIL_DISK | %s" padName))
            nil
        )
    )
)

; ------------------------------------------------------------------------------
; Service Method 1: Create SMD Padstack from SMDPadSpec DTO
; ------------------------------------------------------------------------------
procedure( svcCreateSMDPad(spec)
    let( (padName padX padY shape
          maskX maskY pasteX pasteY
          dPadX dPadY dMaskX dMaskY dPasteX dPasteY
          padList psId summary)

        padName = spec->name
        padX    = spec->padX
        padY    = spec->padY
        shape   = if( spec->shape then spec->shape else 'RECTANGLE )

        ; Apply rules from config/design_rules.il
        maskX   = padX + g_Rule_SolderMaskOversize
        maskY   = padY + g_Rule_SolderMaskOversize
        pasteX  = padX + g_Rule_PasteMaskOffset
        pasteY  = padY + g_Rule_PasteMaskOffset

        ; Convert mm to active design units
        dPadX   = utilToDesignUnits(padX)
        dPadY   = utilToDesignUnits(padY)
        dMaskX  = utilToDesignUnits(maskX)
        dMaskY  = utilToDesignUnits(maskY)
        dPasteX = utilToDesignUnits(pasteX)
        dPasteY = utilToDesignUnits(pasteY)

        padList = list(
            make_axlPadStackPad(
                ?layer "BEGIN LAYER"
                ?type 'REGULAR
                ?figure shape
                ?figureSize list(dPadX dPadY)
            )
            make_axlPadStackPad(
                ?layer "SOLDERMASK_TOP"
                ?type 'REGULAR
                ?figure shape
                ?figureSize list(dMaskX dMaskY)
            )
            make_axlPadStackPad(
                ?layer "PASTEMASK_TOP"
                ?type 'REGULAR
                ?figure shape
                ?figureSize list(dPasteX dPasteY)
            )
        )

        psId = axlDBCreatePadStack(padName nil padList t)
        if( psId then
            summary = sprintf(nil "SMD Copper=%.3fx%.3fmm Mask=%.3fx%.3fmm" padX padY maskX maskY)
            svcSavePadstackToOutput(padName summary)
        else
            printf("[SERVICE ERROR] axlDBCreatePadStack failed for %s\n" padName)
            repoAppendLog(strcat(g_Out_LogDir "/build.log") sprintf(nil "FAIL_DB | %s" padName))
        )
        psId
    )
)

; ------------------------------------------------------------------------------
; Internal Helper: Builds a single Through-Hole Padstack ('SQUARE or 'CIRCLE)
; ------------------------------------------------------------------------------
procedure( svcBuildSinglePTH(padName drillDia padDia shapeFig)
    let( (maskDia dDrill dTol dPad dMask drillSpec padList psId summary)
        maskDia = padDia + g_Rule_SolderMaskOversize

        dDrill  = utilToDesignUnits(drillDia)
        dTol    = utilToDesignUnits(g_Rule_DrillTolerance)
        dPad    = utilToDesignUnits(padDia)
        dMask   = utilToDesignUnits(maskDia)

        drillSpec = make_axlPadStackDrill(
            ?drillDiameter dDrill
            ?figure 'CIRCLE
            ?figureSize list(dDrill dDrill)
            ?plating 'PLATED
            ?plusTolerance dTol
            ?minusTolerance dTol
        )

        padList = list(
            make_axlPadStackPad(
                ?layer "BEGIN LAYER"
                ?type 'REGULAR
                ?figure shapeFig
                ?figureSize list(dPad dPad)
            )
            make_axlPadStackPad(
                ?layer "DEFAULT INTERNAL"
                ?type 'REGULAR
                ?figure 'CIRCLE
                ?figureSize list(dPad dPad)
            )
            make_axlPadStackPad(
                ?layer "END LAYER"
                ?type 'REGULAR
                ?figure shapeFig
                ?figureSize list(dPad dPad)
            )
            make_axlPadStackPad(
                ?layer "SOLDERMASK_TOP"
                ?type 'REGULAR
                ?figure shapeFig
                ?figureSize list(dMask dMask)
            )
            make_axlPadStackPad(
                ?layer "SOLDERMASK_BOTTOM"
                ?type 'REGULAR
                ?figure shapeFig
                ?figureSize list(dMask dMask)
            )
        )

        psId = axlDBCreatePadStack(padName drillSpec padList t 'THROUGH)
        if( psId then
            summary = sprintf(nil "PTH %s Drill=%.3fmm Pad=%.3fmm Mask=%.3fmm"
                              symbolToString(shapeFig) drillDia padDia maskDia)
            svcSavePadstackToOutput(padName summary)
        else
            printf("[SERVICE ERROR] axlDBCreatePadStack failed for %s\n" padName)
            repoAppendLog(strcat(g_Out_LogDir "/build.log") sprintf(nil "FAIL_DB | %s" padName))
        )
        psId
    )
)

; ------------------------------------------------------------------------------
; Service Method 2: Create Through-Hole Pair (s_* and c_*) from PTHPadSpec DTO
; ------------------------------------------------------------------------------
procedure( svcCreatePTHPair(spec)
    let( (drillDia oversize padDia sqName cirName sqId cirId)
        drillDia = spec->drillDia
        oversize = if( spec->ringOversize then spec->ringOversize else g_Rule_PTH_RingOversize )
        padDia   = drillDia + oversize

        if( spec->genSquare then
            sqName = utilBuildPTHName("s" padDia drillDia)
            sqId   = svcBuildSinglePTH(sqName drillDia padDia 'SQUARE)
        )

        if( spec->genCircle then
            cirName = utilBuildPTHName("c" padDia drillDia)
            cirId   = svcBuildSinglePTH(cirName drillDia padDia 'CIRCLE)
        )

        list(sqId cirId)
    )
)

; ------------------------------------------------------------------------------
; Service Method 3: Batch Execution Helpers for Catalog Lists
; ------------------------------------------------------------------------------
procedure( svcRunSMDBatch(smdSpecList)
    let( (count)
        count = 0
        foreach( spec smdSpecList
            if( svcCreateSMDPad(spec) then
                count = count + 1
            )
        )
        printf("[SERVICE] SMD Batch Complete: %d/%d succeeded.\n" count length(smdSpecList))
        count
    )
)

procedure( svcRunPTHBatch(pthSpecList)
    let( (count)
        count = 0
        foreach( spec pthSpecList
            if( svcCreatePTHPair(spec) then
                count = count + 1
            )
        )
        printf("[SERVICE] PTH Batch Complete: %d/%d pairs processed.\n" count length(pthSpecList))
        count
    )
)