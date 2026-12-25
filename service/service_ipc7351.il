; ==============================================================================
; Service Layer: IPC-7351 & Manual SMD Padstack Calculation & Creation
; Rules:
;   - TOP            : padWidth x padLength
;   - PASTEMASK_TOP  : 1:1 with TOP
;   - SOLDERMASK_TOP : PASTEMASK_TOP + smExpTotalMm (default 0.127 mm / 5 mil total)
;   - Naming         : Dynamic r_WxL in hundredths of mm (e.g. 0.30x1.91 -> r_030x191)
; File: service_ipc7351.il
; ==============================================================================

procedure( utilEnsureDir(dirPath)
    if( !isDir(dirPath) then
        createDir(dirPath)
    )
    dirPath
)

; --- Rounding Helpers ---
procedure( utilRoundToStep(val step)

    round(val / step) * step
)

procedure( utilApplyIpcRound(val mode)
    cond(
        (mode == "EVEN2"  utilRoundToStep(val 0.02))
        (mode == "DEC1"   utilRoundToStep(val 0.10))
        (mode == "STEP05" utilRoundToStep(val 0.05))
        (t                utilRoundToStep(val 0.01))
    )
)

; --- Dynamic Padstack Name Helper (e.g., 0.30 x 1.91 mm -> "r_030x191") ---
procedure( utilMakeIpcPadName(padWidMm padLenMm @optional (prefix "r"))
    let( (wInt lInt)
        wInt = round(padWidMm * 100.0)
        lInt = round(padLenMm * 100.0)
        sprintf(nil "%s_%03dx%03d" prefix wInt lInt)
    )
)

; --- Create SMD Padstack in Allegro DB & Save .pad File to Disk ---
procedure( svcCreateIpcSmdPadstack(padName padWidthMm padLengthMm @optional (smExpTotalMm 0.127))
    prog( (effName effSmExpMm wDU lDU pmW pmL smW smL padList outPath logPath)

        if( padWidthMm <= 0.0 || padLengthMm <= 0.0 then
            printf("[SERVICE ERROR] Invalid padstack dimensions: W=%.3f L=%.3f mm\n"
                padWidthMm padLengthMm)
            return(nil)
        )

        ; Auto-name if blank/AUTO + default 5 mil SM + reuse check
        effName = if( !padName || padName == "" || upperCase(padName) == "AUTO"
                      utilMakeIpcPadName(padWidthMm padLengthMm "r")
                      padName )

        effSmExpMm = if( smExpTotalMm && smExpTotalMm > 0.0 smExpTotalMm 0.127 )

        if( axlLoadPadstack(effName) then
            printf("[SERVICE] Padstack '%s' already exists in DB - reusing it.\n" effName)
            return(effName)
        )

        ; 1. BEGIN LAYER (Copper Top)
        wDU = utilToDesignUnits(padWidthMm)
        lDU = utilToDesignUnits(padLengthMm)

        ; 2. PASTEMASK_TOP = 1:1 with BEGIN LAYER
        pmW = wDU
        pmL = lDU

        ; 3. SOLDERMASK_TOP = PASTEMASK_TOP + effSmExpMm
        smW = utilToDesignUnits(padWidthMm  + effSmExpMm)
        smL = utilToDesignUnits(padLengthMm + effSmExpMm)

        ; Note: No "PIN/" prefix here; axlDBCreatePadStack adds it internally
        padList = list(
            make_axlPadStackPad(
                ?layer "TOP"
                ?type 'REGULAR
                ?figure 'RECTANGLE
                ?figureSize list(wDU lDU)
            )
            make_axlPadStackPad(
                ?layer "PASTEMASK_TOP"
                ?type 'REGULAR
                ?figure 'RECTANGLE
                ?figureSize list(pmW pmL)
            )
            make_axlPadStackPad(
                ?layer "SOLDERMASK_TOP"
                ?type 'REGULAR
                ?figure 'RECTANGLE
                ?figureSize list(smW smL)
            )
        )

        if( axlDBCreatePadStack(effName nil padList t) then
            ; Save .pad file to disk
            utilEnsureDir(g_Out_PadDir)
            outPath = strcat(g_Out_PadDir "/" effName ".pad")
            if( axlPadstackToDisk(effName outPath) then
                printf("[SERVICE] Saved padstack to disk: %s\n" outPath)
            else
                printf("[SERVICE WARN] Created in DB, but failed to save .pad to disk: %s\n" outPath)
            )

            logPath = strcat(g_Out_LogDir "/build.log")
            repoAppendLog(logPath sprintf(nil
                "IPC_PAD_CREATE | Name=%s | Top=%.2fx%.2fmm | PM(1:1)=%.2fx%.2fmm | SM(+%.3fmm)=%.2fx%.2fmm | File=%s"
                effName
                padWidthMm padLengthMm
                padWidthMm padLengthMm
                effSmExpMm
                (padWidthMm + effSmExpMm) (padLengthMm + effSmExpMm)
                outPath))

            printf("[SERVICE] Created SMD Padstack '%s' | Top/PM=%.2f x %.2f mm | SM=%.2f x %.2f mm.\n"
                   effName padWidthMm padLengthMm
                   (padWidthMm + effSmExpMm) (padLengthMm + effSmExpMm))
            return(effName)
        else
            printf("[SERVICE ERROR] Failed to create padstack '%s'.\n" effName)
            return(nil)
        )
    )
)

; --- Main IPC-7351 Service ---
procedure( svcCalcAndBuildIpc7351Pad(padName pkgType pitchMm
                                     lMin lMax sMin sMax wMin wMax
                                     createPad
                                     @optional (density nil) (aMax nil) (leadTolT1 nil))
    prog( (effDensity fabTol plcTol smExpTotalMm goals
           jt jh js cyc rt rh rs swapZT_GH
           jForZ jForG cL cS cW zRaw gRaw xRaw
           zMax gMin xMax padLen padWid padCtr effPadName createdName)

        effDensity   = if(density density g_IPC_DefaultDensity)
        fabTol       = g_IPC_FabTolMm
        plcTol       = g_IPC_PlacementTolMm
        smExpTotalMm = if(boundp('g_IPC_SolderMaskExpTotalMm) && g_IPC_SolderMaskExpTotalMm
                          g_IPC_SolderMaskExpTotalMm
                          0.127)

        goals = repoGetIpc7351Goals(pkgType effDensity pitchMm sMin aMax leadTolT1)
        if( !goals then return(nil))

        jt        = nth(0 goals)
        jh        = nth(1 goals)
        js        = nth(2 goals)
        cyc       = nth(3 goals)
        rt        = nth(4 goals)
        rh        = nth(5 goals)
        rs        = nth(6 goals)
        swapZT_GH = nth(7 goals)

        jForZ = if(swapZT_GH jh jt)
        jForG = if(swapZT_GH jt jh)

        cL = lMax - lMin
        cS = sMax - sMin
        cW = wMax - wMin

        zRaw = lMin + (2.0 * jForZ) + sqrt(cL*cL + fabTol*fabTol + plcTol*plcTol)
        gRaw = sMax - (2.0 * jForG) - sqrt(cS*cS + fabTol*fabTol + plcTol*plcTol)
        xRaw = wMin + (2.0 * js)    + sqrt(cW*cW + fabTol*fabTol + plcTol*plcTol)

        zMax   = utilApplyIpcRound(zRaw rt)
        gMin   = utilApplyIpcRound(gRaw rh)
        xMax   = utilApplyIpcRound(xRaw rs)
        padLen = (zMax - gMin) / 2.0
        padWid = xMax
        padCtr = (zMax + gMin) / 2.0

        ; Generate dynamic r_WxL name if blank or AUTO
        effPadName = if( !padName || padName == "" || upperCase(padName) == "AUTO"
                         utilMakeIpcPadName(padWid padLen "r")
                         padName )

        printf("[SERVICE] IPC-7351 (%s | %s | Pitch %.3fmm): Name=%s | Pad=%.2f x %.2f mm (Ctr=%.2f mm, Cyc=%.2f mm)\n"
               pkgType effDensity pitchMm effPadName padWid padLen padCtr cyc)

        if( createPad then
            createdName = svcCreateIpcSmdPadstack(effPadName padWid padLen smExpTotalMm)
            if( !createdName then
                return(nil)
            )
            effPadName = createdName
        )

        ; Return 8 items so nth(7 res) is effPadName
        return(list(zMax gMin xMax padLen padWid padCtr cyc effPadName))
    )
)