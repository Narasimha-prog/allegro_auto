; ==============================================================================
; Service Layer: IPC-7351 SMD Padstack Calculation & Creation
; Rules (from config.il):
;   - BEGIN LAYER    : padWidth x padLength (from IPC-7351 RSS)
;   - PASTEMASK_TOP  : 1:1 with BEGIN LAYER
;   - SOLDERMASK_TOP : PASTEMASK_TOP + g_IPC_SolderMaskExpTotalMm (default 0.127 mm / 5 mil total)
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

; --- Create SMD Padstack in Allegro DB & Save .pad File to Disk ---
procedure( svcCreateIpcSmdPadstack(padName padWidthMm padLengthMm smExpTotalMm)
    let( (wDU lDU pmW pmL smW smL padList outPath logPath)

        ; 1. BEGIN LAYER (Copper Top)
        wDU = utilToDesignUnits(padWidthMm)
        lDU = utilToDesignUnits(padLengthMm)

        ; 2. PASTEMASK_TOP = 1:1 with BEGIN LAYER
        pmW = wDU
        pmL = lDU

        ; 3. SOLDERMASK_TOP = PASTEMASK_TOP + g_IPC_SolderMaskExpTotalMm
        smW = utilToDesignUnits(padWidthMm  + smExpTotalMm)
        smL = utilToDesignUnits(padLengthMm + smExpTotalMm)

        padList = list(
            make_axlPadStackPad(
                ?layer "PIN/TOP"
                ?type 'REGULAR
                ?figure 'RECTANGLE
                ?figureSize list(wDU lDU)
            )
            make_axlPadStackPad(
                ?layer "PIN/PASTEMASK_TOP"
                ?type 'REGULAR
                ?figure 'RECTANGLE
                ?figureSize list(pmW pmL)
            )
            make_axlPadStackPad(
                ?layer "PIN/SOLDERMASK_TOP"
                ?type 'REGULAR
                ?figure 'RECTANGLE
                ?figureSize list(smW smL)
            )
        )

        if( axlDBCreatePadStack(padName nil padList t) then
            ; Save .pad file to disk
            utilEnsureDir(g_Out_PadDir)
            outPath = strcat(g_Out_PadDir "/" padName ".pad")
            if( axlPadstackToDisk(padName outPath) then
                printf("[SERVICE] Saved padstack to disk: %s\n" outPath)
            else
                printf("[SERVICE WARN] Created in DB, but failed to save .pad to disk: %s\n" outPath)
            )

            logPath = strcat(g_Out_LogDir "/build.log")
            repoAppendLog(logPath sprintf(nil
                "IPC_PAD_CREATE | Name=%s | Top=%.2fx%.2fmm | PM(1:1)=%.2fx%.2fmm | SM(+%.3fmm)=%.2fx%.2fmm | File=%s"
                padName
                padWidthMm padLengthMm
                padWidthMm padLengthMm
                smExpTotalMm
                (padWidthMm + smExpTotalMm) (padLengthMm + smExpTotalMm)
                outPath))

            printf("[SERVICE] Created SMD Padstack '%s' | Top/PM=%.2f x %.2f mm | SM=%.2f x %.2f mm.\n"
                   padName padWidthMm padLengthMm
                   (padWidthMm + smExpTotalMm) (padLengthMm + smExpTotalMm))
            t
        else
            printf("[SERVICE ERROR] Failed to create padstack '%s'.\n" padName)
            nil
        )
    )
)

; --- Main IPC-7351 Service ---
procedure( svcCalcAndBuildIpc7351Pad(padName pkgType pitchMm
                                     lMin lMax sMin sMax wMin wMax
                                     createPad
                                     @optional (density nil) (aMax nil) (leadTolT1 nil))
    let( (effDensity fabTol plcTol smExpTotalMm goals
          jt jh js cyc rt rh rs swapZT_GH
          jForZ jForG cL cS cW zRaw gRaw xRaw
          zMax gMin xMax padLen padWid padCtr)

        effDensity   = if(density density g_IPC_DefaultDensity)
        fabTol       = g_IPC_FabTolMm
        plcTol       = g_IPC_PlacementTolMm
        smExpTotalMm = g_IPC_SolderMaskExpTotalMm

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

        printf("[SERVICE] IPC-7351 (%s | %s | Pitch %.3fmm): Pad=%.2f x %.2f mm (Ctr=%.2f mm, Cyc=%.2f mm)\n"
               pkgType effDensity pitchMm padWid padLen padCtr cyc)

        if( createPad then
            svcCreateIpcSmdPadstack(padName padWid padLen smExpTotalMm)
        )

        list(zMax gMin xMax padLen padWid padCtr cyc)
    )
)