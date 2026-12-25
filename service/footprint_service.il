; ==============================================================================
; Service Layer: 7-Stage Ant-Style, Board-Driven IPC-7351 Footprint Builder
; Uses strictly Pitch X (Horiz) and Pitch Y (Vert) — NO Row Span inputs.
; Supports disabling ANY individual stage via skipFlags list:
;   (skipAssy skipSilk skipPb skipRefdes skipPin1)
; Line Widths & Geometry:
;   Stage 3 (ASSEMBLY_TOP)    : 5.0 mils (0.127 mm)
;   Stage 4 (SILKSCREEN_TOP)  : 6.0 mils (0.1524 mm), +10 mil (0.254 mm) clearance
;   Stage 5 (PLACE_BOUND_TOP) : Silkscreen + Courtyard Margin (default 0.25 mm)
;   Stage 6 (REF DES)         : Assembly at center, Silk above Place Bound top
;   Stage 7 (PIN 1 INDEX)     : Line circle, width 6.0 mils (0.1524 mm), R = 0.1 mm
; File: service_footprint.il
; ==============================================================================

; --- Helper: Build closed rectangle path from half-widths ---
procedure( svcMakeRectPath(origX origY halfW halfL)
    let( (x1 y1 x2 y2)
        x1 = origX - halfW
        y1 = origY - halfL
        x2 = origX + halfW
        y2 = origY + halfL
        list(
            list(x1 y1)
            list(x2 y1)
            list(x2 y2)
            list(x1 y2)
            list(x1 y1)
        )
    )
)

; --- Helper: Parse "pinNum" or "pinNum:overridePadName" ---
procedure( svcParsePinSpec(spec defaultPad)
    let( (parts pNum pPad)
        if( !spec || spec == "nil" || spec == "" then
            nil
        else
            parts = parseString(spec ":")
            pNum = car(parts)
            pPad = if( cdr(parts) cadr(parts) defaultPad )
            list(pNum pPad)
        )
    )
)

; --- Helper: Guaranteed Connect Pin (with pin number, NOT mechanical) ---
procedure( svcCreateConnectPin(pPad x y rotDeg pNum)
    let( (numStr pinText)
        numStr = if( stringp(pNum) pNum sprintf(nil "%L" pNum) )

        if( !numStr || numStr == "" || numStr == "nil" then
            printf("[PIN WARN] Empty pin number for pad %s — skipping.\n" pPad)
            nil
        else
            pinText = make_axlPinText(
                ?number numStr
                ?offset list(0.0 0.0)
                ?text   make_axlTextOrientation(
                            ?textBlock "1"
                            ?rotation  0.0
                            ?mirrored  nil
                            ?justify   "center"
                        )
            )
            axlDBCreatePin(pPad list(x y) pinText rotDeg nil)
        )
    )
)

; --- Helper: Export padstack from current design DB (RAM) to disk (.pad) ---
procedure( svcExportPadToDisk(padName outDir)
    let( (ok oldDir)
        if( !isDir(outDir) then createDir(outDir) )

        oldDir = getWorkingDir()
        changeWorkingDir(outDir)
        ok = axlPadstackToDisk(padName)
        changeWorkingDir(oldDir)

        if( ok then
            printf("[PAD] Exported %s.pad from DB to %s\n" padName outDir)
            t
        else
            printf("[PAD WARN] axlPadstackToDisk failed for %s\n" padName)
            nil
        )
    )
)

; --- Stage 1 Helper: Create/Reuse Manual SMD Padstack & Export to Disk ---
procedure( svcBuildManualSmdPad(padName padW padL outDir)
    let( (smExp padList psId)
        if( !isDir(outDir) then createDir(outDir) )

        psId = axlLoadPadstack(padName)
        unless( psId
            smExp = if( boundp('g_Rule_SolderMaskOversize) g_Rule_SolderMaskOversize 0.10 )

            padList = list(
                make_axlPadStackPad(?layer "TOP"
                    ?type 'REGULAR ?figure 'RECTANGLE
                    ?figureSize list(padW padL))
                make_axlPadStackPad(?layer "SOLDERMASK_TOP"
                    ?type 'REGULAR ?figure 'RECTANGLE
                    ?figureSize list((padW + smExp) (padL + smExp)))
                make_axlPadStackPad(?layer "PASTEMASK_TOP"
                    ?type 'REGULAR ?figure 'RECTANGLE
                    ?figureSize list(padW padL))
            )
            psId = axlDBCreatePadStack(padName nil padList t)
        )

        if( psId then
            svcExportPadToDisk(padName outDir)
            psId
        else
            printf("[PAD ERROR] Could not create or load padstack: %s\n" padName)
            nil
        )
    )
)

; --- Helper: Find live (x y) of a specific pin number on canvas ---
procedure( svcGetPinXY(pinNum)
    let( (target sel found)
        target = if( stringp(pinNum) pinNum sprintf(nil "%L" pinNum) )
        axlClearSelSet()
        axlSetFindFilter(?enabled list("NOALL" "PINS") ?onButtons list("NOALL" "PINS"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        axlClearSelSet()

        foreach( pin sel
            when( pin->number == target && pin->xy
                found = pin->xy
            )
        )
        found
    )
)

; --- Helper: Read live bounding box & Pin 1 coordinates from canvas ---
procedure( svcGetBoardPinBounds()
    let( (sel minX minY maxX maxY bb p1X p1Y)
        axlClearSelSet()
        axlSetFindFilter(?enabled list("NOALL" "PINS") ?onButtons list("NOALL" "PINS"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        axlClearSelSet()

        if( !sel then
            nil
        else
            foreach( pin sel
                bb = pin->bBox
                when( bb
                    minX = if( minX min(minX caar(bb))  caar(bb) )
                    minY = if( minY min(minY cadar(bb)) cadar(bb) )
                    maxX = if( maxX max(maxX caadr(bb)) caadr(bb) )
                    maxY = if( maxY max(maxY cadadr(bb)) cadadr(bb) )
                )
                when( pin->number == "1" && pin->xy
                    p1X = car(pin->xy)
                    p1Y = cadr(pin->xy)
                )
            )
            list(minX minY maxX maxY p1X p1Y)
        )
    )
)

; --- Helper: Read live bounding box from any geometry layer on canvas ---
procedure( svcGetLayerBounds(layerName)
    let( (sel minX minY maxX maxY bb)
        axlClearSelSet()
        axlSetFindFilter(?enabled list("NOALL" "LINES" "SHAPES")
                         ?onButtons list("NOALL" "LINES" "SHAPES"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        axlClearSelSet()

        foreach( obj sel
            when( obj->layer == layerName && obj->bBox
                bb = obj->bBox
                minX = if( minX min(minX caar(bb))  caar(bb) )
                minY = if( minY min(minY cadar(bb)) cadar(bb) )
                maxX = if( maxX max(maxX caadr(bb)) caadr(bb) )
                maxY = if( maxY max(maxY cadadr(bb)) cadadr(bb) )
            )
        )
        if( minX && minY && maxX && maxY then
            list(minX minY maxX maxY)
        else
            nil
        )
    )
)

; --- Helper: Check if ANY object exists on a specific layer ---
procedure( svcLayerHasData(layerName)
    let( (sel found)
        axlClearSelSet()
        axlSetFindFilter(?enabled list("NOALL" "LINES" "SHAPES" "TEXT")
                         ?onButtons list("NOALL" "LINES" "SHAPES" "TEXT"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        axlClearSelSet()
        found = nil
        foreach( obj sel
            when( obj->layer == layerName
                found = t
            )
        )
        found
    )
)

; --- Freehand 4-Direction Relative / Anchor Pin Placement ---
; dir: "LEFT" | "RIGHT" | "ABOVE" | "BELOW"
; refPinNum: "" / "nil" -> Anchor from origin (HALF pitch)
;            "3"        -> Relative to live Pin 3 (FULL pitch)
procedure( svcPlacePinRelative(pPad pNum dir refPinNum
                               origX origY pitchX pitchY rotDeg)
    prog( (refXY rx ry x y)
        if( !axlLoadPadstack(pPad) then
            printf("[PIN ERROR] Pad '%s' not found in padpath.\n" pPad)
            return(nil)
        )
        if( !pitchY || pitchY <= 0.0 then pitchY = pitchX )

        if( refPinNum && refPinNum != "" && refPinNum != "nil" then
            refXY = svcGetPinXY(refPinNum)
            if( !refXY then
                printf("[PIN ERROR] Reference Pin '%s' not found on canvas.\n" refPinNum)
                return(nil)
            )
            rx = car(refXY)
            ry = cadr(refXY)

            case( dir
                ("LEFT"   x = rx - pitchX   y = ry)
                ("RIGHT"  x = rx + pitchX   y = ry)
                ("ABOVE"  x = rx            y = ry + pitchY)
                ("BELOW"  x = rx            y = ry - pitchY)
                (t        x = rx            y = ry)
            )
        else
            case( dir
                ("LEFT"   x = origX - (pitchX / 2.0)  y = origY)
                ("RIGHT"  x = origX + (pitchX / 2.0)  y = origY)
                ("ABOVE"  x = origX                   y = origY + (pitchY / 2.0))
                ("BELOW"  x = origX                   y = origY - (pitchY / 2.0))
                (t        x = origX                   y = origY)
            )
        )

        if( svcCreateConnectPin(pPad x y rotDeg pNum) then
            axlVisibleUpdate(t)
            axlFlushDisplay()
            axlUIWUpdate(nil)
            printf("[PIN FREEHAND] Pin %s (%s) %s of %s -> (%.2f, %.2f)\n"
                pNum pPad dir
                (if (refPinNum && refPinNum != "") refPinNum "ORIGIN")
                x y)
            return(t)
        else
            return(nil)
        )
    )
)

; --- Bulk Pin Placement (Strict Pitch X / Pitch Y, Odd/Even Centered) ---
procedure( svcStepPlacePins(padName leftPins rightPins pitchX
                            topPins botPins
                            @optional (origX 0.0) (origY 0.0)
                                      (pitchY 0.0) (padRot 0.0))
    prog( (nL nR nT nB i py px yStart xStart halfX halfY
           pinSpec pNum pPad pRot)
        if( !pitchX || pitchX <= 0.0 then pitchX = 0.0 )
        if( !pitchY || pitchY <= 0.0 then pitchY = pitchX )

        halfX = pitchX / 2.0
        halfY = pitchY / 2.0

        axlClearSelSet()
        axlSetFindFilter(?enabled list("ALL") ?onButtons list("ALL"))
        axlAddSelectAll()
        axlDeleteObject(axlGetSelSet())
        axlClearSelSet()

        nL = length(leftPins)
        nR = length(rightPins)
        nT = length(topPins)
        nB = length(botPins)

        if( nL > 0 then
            yStart = origY + (((nL - 1) * pitchY) / 2.0)
            for( i 0 (nL - 1)
                pinSpec = svcParsePinSpec(nth(i leftPins) padName)
                when( pinSpec
                    pNum = car(pinSpec)
                    pPad = cadr(pinSpec)
                    pRot = 0.0 + padRot
                    py   = yStart - (i * pitchY)
                    svcCreateConnectPin(pPad (origX - halfX) py pRot pNum)
                )
            )
        )

        if( nR > 0 then
            yStart = origY - (((nR - 1) * pitchY) / 2.0)
            for( i 0 (nR - 1)
                pinSpec = svcParsePinSpec(nth(i rightPins) padName)
                when( pinSpec
                    pNum = car(pinSpec)
                    pPad = cadr(pinSpec)
                    pRot = 180.0 + padRot
                    py   = yStart + (i * pitchY)
                    svcCreateConnectPin(pPad (origX + halfX) py pRot pNum)
                )
            )
        )

        if( nB > 0 then
            xStart = origX - (((nB - 1) * pitchX) / 2.0)
            for( i 0 (nB - 1)
                pinSpec = svcParsePinSpec(nth(i botPins) padName)
                when( pinSpec
                    pNum = car(pinSpec)
                    pPad = cadr(pinSpec)
                    pRot = 90.0 + padRot
                    px   = xStart + (i * pitchX)
                    svcCreateConnectPin(pPad px (origY - halfY) pRot pNum)
                )
            )
        )

        if( nT > 0 then
            xStart = origX + (((nT - 1) * pitchX) / 2.0)
            for( i 0 (nT - 1)
                pinSpec = svcParsePinSpec(nth(i topPins) padName)
                when( pinSpec
                    pNum = car(pinSpec)
                    pPad = cadr(pinSpec)
                    pRot = 270.0 + padRot
                    px   = xStart - (i * pitchX)
                    svcCreateConnectPin(pPad px (origY + halfY) pRot pNum)
                )
            )
        )

        axlVisibleUpdate(t)
        axlFlushDisplay()
        axlUIWUpdate(nil)
        printf("[SERVICE] Placed pins centered at (%.2f, %.2f) | pitchX=%.2f pitchY=%.2f\n"
            origX origY pitchX pitchY)
        return(t)
    )
)

; --- STAGE 2: Ensure PINS exist on canvas (keeps manual pins if present) ---
procedure( svcTargetPins(padName leftPins rightPins pitchX
                         topPins botPins
                         @optional (origX 0.0) (origY 0.0)
                                   (pitchY 0.0) (padRot 0.0))
    if( svcGetBoardPinBounds() then
        printf("[ANT] Stage 2: PINS already exist on canvas, skipping.\n")
        t
    else
        if( !axlLoadPadstack(padName) then
            printf("[ANT ERROR] Pad '%s' not found in padpath. Build pad first.\n" padName)
            nil
        else
            svcStepPlacePins(padName leftPins rightPins pitchX
                             topPins botPins origX origY pitchY padRot)
            printf("[ANT] Stage 2: Placed connect pins from Footprint Tab.\n")
            t
        )
    )
)

; --- STAGE 3: ASSEMBLY_TOP (line width = 5.0 mils / 0.127 mm) ---
procedure( svcTargetAssembly(origX origY bodyW bodyL @optional skipFlags)
    if( skipFlags && nth(0 skipFlags) then
        printf("[ANT] Stage 3: ASSEMBLY_TOP disabled (skipped).\n")
        t
    else
        if( svcLayerHasData("PACKAGE GEOMETRY/ASSEMBLY_TOP") then
            printf("[ANT] Stage 3: ASSEMBLY_TOP already exists, skipping.\n")
            t
        else
            let( (assyW halfW halfL pts)
                assyW = 0.127
                halfW = bodyW / 2.0
                halfL = bodyL / 2.0

                pts = svcMakeRectPath(origX origY halfW halfL)
                axlDBCreateLine(pts assyW "PACKAGE GEOMETRY/ASSEMBLY_TOP")

                axlVisibleUpdate(t)
                axlFlushDisplay()
                axlUIWUpdate(nil)
                printf("[ANT] Stage 3: Built ASSEMBLY_TOP (5.0 mil / 0.127 mm): %.2fx%.2f mm\n" bodyW bodyL)
                t
            )
        )
    )
)

; --- STAGE 4: SILKSCREEN_TOP (line width = 6.0 mils / 0.1524 mm) ---
procedure( svcTargetSilkscreen(origX origY bodyW bodyL @optional skipFlags)
    svcTargetAssembly(origX origY bodyW bodyL skipFlags)

    if( skipFlags && nth(1 skipFlags) then
        printf("[ANT] Stage 4: SILKSCREEN_TOP disabled (skipped).\n")
        t
    else
        if( svcLayerHasData("PACKAGE GEOMETRY/SILKSCREEN_TOP") then
            printf("[ANT] Stage 4: SILKSCREEN_TOP already exists, skipping.\n")
            t
        else
            let( (assyBounds pinBounds assyExtX assyExtY pinExtX pinExtY
                  silkW clearance10mil silkHalfW silkHalfL pts)

                assyBounds = svcGetLayerBounds("PACKAGE GEOMETRY/ASSEMBLY_TOP")
                if( assyBounds then
                    assyExtX = max(abs(nth(0 assyBounds) - origX) abs(nth(2 assyBounds) - origX))
                    assyExtY = max(abs(nth(1 assyBounds) - origY) abs(nth(3 assyBounds) - origY))
                else
                    assyExtX = bodyW / 2.0
                    assyExtY = bodyL / 2.0
                )

                pinBounds = svcGetBoardPinBounds()
                if( pinBounds then
                    pinExtX = max(abs(nth(0 pinBounds) - origX) abs(nth(2 pinBounds) - origX))
                    pinExtY = max(abs(nth(1 pinBounds) - origY) abs(nth(3 pinBounds) - origY))
                else
                    pinExtX = 0.0
                    pinExtY = 0.0
                )

                clearance10mil = 0.254
                silkW     = 0.1524
                silkHalfW = max(assyExtX pinExtX) + clearance10mil
                silkHalfL = max(assyExtY pinExtY) + clearance10mil

                pts = svcMakeRectPath(origX origY silkHalfW silkHalfL)
                axlDBCreateLine(pts silkW "PACKAGE GEOMETRY/SILKSCREEN_TOP")

                axlVisibleUpdate(t)
                axlFlushDisplay()
                axlUIWUpdate(nil)
                printf("[ANT] Stage 4: Built SILKSCREEN_TOP (6.0 mil / 0.1524 mm): %.2fx%.2f mm\n"
                    (silkHalfW * 2.0) (silkHalfL * 2.0))
                t
            )
        )
    )
)

; --- STAGE 5: PLACE_BOUND_TOP (Silkscreen + Courtyard Margin) ---
procedure( svcTargetPlaceBound(origX origY bodyW bodyL pkgHeightMax @optional skipFlags)
    svcTargetSilkscreen(origX origY bodyW bodyL skipFlags)

    if( skipFlags && nth(2 skipFlags) then
        printf("[ANT] Stage 5: PLACE_BOUND_TOP disabled (skipped).\n")
        t
    else
        if( svcLayerHasData("PACKAGE GEOMETRY/PLACE_BOUND_TOP") then
            printf("[ANT] Stage 5: PLACE_BOUND_TOP already exists, skipping.\n")
            t
        else
            let( (silkBounds pbMargin pbHalfW pbHalfL pbShape)
                pbMargin   = if( boundp('g_Rule_CourtyardMargin) g_Rule_CourtyardMargin 0.25 )
                silkBounds = svcGetLayerBounds("PACKAGE GEOMETRY/SILKSCREEN_TOP")

                if( silkBounds then
                    pbHalfW = max(abs(nth(0 silkBounds) - origX) abs(nth(2 silkBounds) - origX)) + pbMargin
                    pbHalfL = max(abs(nth(1 silkBounds) - origY) abs(nth(3 silkBounds) - origY)) + pbMargin
                else
                    pbHalfW = (bodyW / 2.0) + pbMargin
                    pbHalfL = (bodyL / 2.0) + pbMargin
                )

                pbShape = axlDBCreateRectangle(
                    list(
                        list((origX - pbHalfW) (origY - pbHalfL))
                        list((origX + pbHalfW) (origY + pbHalfL))
                    )
                    t
                    "PACKAGE GEOMETRY/PLACE_BOUND_TOP"
                )
                when( pbShape && pkgHeightMax > 0.0
                    axlDBAddProp(car(pbShape)
                        list(list("PACKAGE_HEIGHT_MAX" sprintf(nil "%.2f mm" pkgHeightMax))))
                )

                axlVisibleUpdate(t)
                axlFlushDisplay()
                axlUIWUpdate(nil)
                printf("[ANT] Stage 5: Built PLACE_BOUND_TOP: %.2fx%.2f mm\n"
                    (pbHalfW * 2.0) (pbHalfL * 2.0))
                t
            )
        )
    )
)

; --- STAGE 6: REF DES (Assembly at center, Silk above Place Bound top) ---
procedure( svcTargetRefDes(origX origY bodyW bodyL pkgHeightMax refDes @optional skipFlags)
    svcTargetPlaceBound(origX origY bodyW bodyL pkgHeightMax skipFlags)

    if( skipFlags && nth(3 skipFlags) then
        printf("[ANT] Stage 6: REF DES disabled (skipped).\n")
        t
    else
        when( refDes && refDes != ""
            let( (pbBounds pbTopY textOrient assyOrient)
                pbBounds = svcGetLayerBounds("PACKAGE GEOMETRY/PLACE_BOUND_TOP")
                pbTopY   = if( pbBounds
                               nth(3 pbBounds)
                               (origY + (bodyL / 2.0)) )

                unless( svcLayerHasData("REF DES/SILKSCREEN_TOP")
                    textOrient = make_axlTextOrientation(
                        ?textBlock if( boundp('g_Rule_SilkRefDesTextBlock) g_Rule_SilkRefDesTextBlock "3" )
                        ?rotation 0.0 ?mirrored nil ?justify "center"
                    )
                    axlDBCreateText(
                        refDes
                        list(origX (pbTopY + 1.0))
                        textOrient
                        "REF DES/SILKSCREEN_TOP"
                        nil
                    )
                )

                unless( svcLayerHasData("REF DES/ASSEMBLY_TOP")
                    assyOrient = make_axlTextOrientation(
                        ?textBlock if( boundp('g_Rule_AssyRefDesTextBlock) g_Rule_AssyRefDesTextBlock
                                       if( boundp('g_Rule_SilkRefDesTextBlock) g_Rule_SilkRefDesTextBlock "3" ) )
                        ?rotation 0.0 ?mirrored nil ?justify "center"
                    )
                    axlDBCreateText(
                        refDes
                        list(origX origY)
                        assyOrient
                        "REF DES/ASSEMBLY_TOP"
                        nil
                    )
                )

                axlVisibleUpdate(t)
                axlFlushDisplay()
                axlUIWUpdate(nil)
                printf("[ANT] Stage 6: Built REF DES labels.\n")
            )
        )
        t
    )
)

; --- STAGE 7: PIN 1 INDEX (line circle, width = 6.0 mils / 0.1524 mm, R = 0.10 mm) ---
procedure( svcTargetPin1Index(origX origY bodyW bodyL pkgHeightMax refDes @optional skipFlags)
    svcTargetRefDes(origX origY bodyW bodyL pkgHeightMax refDes skipFlags)

    if( skipFlags && nth(4 skipFlags) then
        printf("[ANT] Stage 7: PIN 1 INDEX disabled (skipped).\n")
        t
    else
        let( (pinBounds p1X p1Y silkBounds assyBounds silkHalfW assyHalfW
              offSilk offAssy indexLineW indexRad)
            pinBounds = svcGetBoardPinBounds()
            p1X = if( pinBounds nth(4 pinBounds) nil )
            p1Y = if( pinBounds nth(5 pinBounds) nil )

            when( p1X && p1Y
                silkBounds = svcGetLayerBounds("PACKAGE GEOMETRY/SILKSCREEN_TOP")
                silkHalfW  = if( silkBounds
                                 max(abs(nth(0 silkBounds) - origX) abs(nth(2 silkBounds) - origX))
                                 (bodyW / 2.0) )

                assyBounds = svcGetLayerBounds("PACKAGE GEOMETRY/ASSEMBLY_TOP")
                assyHalfW  = if( assyBounds
                                 max(abs(nth(0 assyBounds) - origX) abs(nth(2 assyBounds) - origX))
                                 (bodyW / 2.0) )

                indexLineW = 0.1524
                indexRad   = 0.10

                offSilk = if( p1X < origX (origX - silkHalfW - 0.35) (origX + silkHalfW + 0.35) )
                offAssy = if( p1X < origX (origX - assyHalfW + 0.5)  (origX + assyHalfW - 0.5)  )

                axlDBCreateCircle(list(list(offSilk p1Y) indexRad) indexLineW "PACKAGE GEOMETRY/SILKSCREEN_TOP")
                axlDBCreateCircle(list(list(offAssy p1Y) indexRad) indexLineW "PACKAGE GEOMETRY/ASSEMBLY_TOP")

                axlVisibleUpdate(t)
                axlFlushDisplay()
                axlUIWUpdate(nil)
                printf("[ANT] Stage 7: Built PIN 1 INDEX circles (6.0 mil / 0.1524 mm, R=0.10 mm).\n")
            )
        )
        t
    )
)

; --- Final Action: Save .dra & Compile .psm (respects all skipFlags) ---
procedure( svcSaveAndCompileFootprint(origX origY bodyW bodyL pkgHeightMax refDes fpName padName @optional skipFlags)
    svcTargetPin1Index(origX origY bodyW bodyL pkgHeightMax refDes skipFlags)

    let( (effFpName fpDir draPath psmPath draOk psmOk)
        effFpName = if( fpName && fpName != "" fpName padName )
        fpDir = "C:/DATA/CADENSE/allegro_auto/output/footprints"
        if( !isDir(fpDir) then createDir(fpDir) )

        draPath = strcat(fpDir "/" effFpName ".dra")
        psmPath = strcat(fpDir "/" effFpName ".psm")

        draOk = axlSaveDesign(?design draPath ?noConfirm t)
        if( draOk then
            printf("[SERVICE] Saved DRA: %s\n" draPath)
        else
            printf("[SERVICE WARN] Failed to save DRA: %s\n" draPath)
        )

        psmOk = axlCompileSymbol(?symbol draPath ?silent t)
        if( psmOk then
            printf("[SERVICE] Compiled PSM: %s\n" psmPath)
        else
            printf("[SERVICE WARN] Failed to compile PSM: %s\n" psmPath)
        )

        axlVisibleUpdate(t)
        axlFlushDisplay()
        axlUIWUpdate(nil)
        (draOk && psmOk)
    )
)