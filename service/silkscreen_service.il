; ==============================================================================
; Service Layer: Silkscreen & RefDes Adjustment Engine
; Equivalent to Spring @Service (SilkscreenService.java)
; ==============================================================================

; ------------------------------------------------------------------------------
; Helper: Normalizes rotation angle so silkscreen text reads left-to-right
; or bottom-to-top (snaps 180 -> 0, 270 -> 90)
; ------------------------------------------------------------------------------
procedure( svcNormalizeSilkAngle(angleDeg)
    let( (norm)
        norm = mod(round(angleDeg) 360)
        
        if( norm < 0 then norm = norm + 360 )
        cond(
            ( norm == 180  0.0 )
            ( norm == 270  90.0 )
            ( t            float(norm) )
        )
    )
)

; ------------------------------------------------------------------------------
; Service Method 1: Standardize RefDes Text Block & Readability Angles
; targetSide: "TOP", "BOTTOM", or "BOTH"
; ------------------------------------------------------------------------------
procedure( svcCleanRefDesText(targetSide centerOnOrigin)

    let( (layers allText count oldAngle newAngle deltaAngle symDbid symXY textXY dx dy logPath)
        layers = cond(
            ( targetSide == "TOP"    list("REF DES/SILKSCREEN_TOP") )
            ( targetSide == "BOTTOM" list("REF DES/SILKSCREEN_BOTTOM") )
            ( t                      list("REF DES/SILKSCREEN_TOP" "REF DES/SILKSCREEN_BOTTOM") )
        )

        axlClearSelSet()
        axlSetFindFilter(
            ?enabled  list("noall" "text")
            ?onButtons list("noall" "text")
        )
        axlAddSelectAll()
        allText = axlGetSelSet()
        axlClearSelSet()

        count = 0
        foreach( txtDbid allText
            if( member(txtDbid->layer layers) then
                ; 1. Apply standardized text block size
                txtDbid->textBlock = g_Rule_SilkRefDesTextBlock

                ; 2. Normalize upside-down rotation (180 -> 0, 270 -> 90)
                if( g_Rule_SilkNormalizeAngle then
                    oldAngle   = txtDbid->rotation
                    newAngle   = svcNormalizeSilkAngle(oldAngle)
                    deltaAngle = newAngle - oldAngle
                    if( abs(deltaAngle) > 0.01 then
                        axlTransformObject(txtDbid ?angle deltaAngle ?origin txtDbid->xy)
                    )
                )

                ; 3. Optionally snap RefDes text back to parent component origin
                if( centerOnOrigin && txtDbid->parent && txtDbid->parent->xy then
                    symXY  = txtDbid->parent->xy
                    textXY = txtDbid->xy
                    dx     = xCoord(symXY) - xCoord(textXY)
                    dy     = yCoord(symXY) - yCoord(textXY)
                    if( abs(dx) > 0.001 || abs(dy) > 0.001 then
                        axlTransformObject(txtDbid ?move list(dx dy))
                    )
                )

                count = count + 1
            )
        )

        logPath = strcat(g_Out_LogDir "/build.log")
        repoAppendLog(logPath sprintf(nil "SILK_REFDES | Side=%s | Updated=%d" targetSide count))
        printf("[SERVICE] Silkscreen RefDes cleanup complete: %d items updated (%s).\n" count targetSide)
        count
    )
)

; ------------------------------------------------------------------------------
; Service Method 2: Move All Selected or Named RefDes by Offset (dx, dy in mm)
; ------------------------------------------------------------------------------
procedure( svcNudgeRefDesByName(refDesName dxMm dyMm)

    let( (dx dy allText moved)

        dx = utilToDesignUnits(dxMm)
        dy = utilToDesignUnits(dyMm)

        axlClearSelSet()
        axlSetFindFilter(?enabled list("noall" "text") ?onButtons list("noall" "text"))
        axlAddSelectAll()
        allText = axlGetSelSet()
        axlClearSelSet()

        moved = nil
        foreach( txtDbid allText
            if( txtDbid->text == refDesName &&
                (txtDbid->layer == "REF DES/SILKSCREEN_TOP" || txtDbid->layer == "REF DES/SILKSCREEN_BOTTOM") then
                axlTransformObject(txtDbid ?move list(dx dy))
                moved = t
                printf("[SERVICE] Nudged %s by (%.2f, %.2f) mm\n" refDesName dxMm dyMm)
            )
        )
        if( !moved then
            printf("[SERVICE WARN] RefDes %s not found on silkscreen layers.\n" refDesName)
        )
        moved
    )
)

; ------------------------------------------------------------------------------
; Service Method 3: Generate Clipped Manufacturing Silkscreen (AUTOSILK)
; Clips silkscreen lines/text against SOLDERMASK openings using design rules
; ------------------------------------------------------------------------------
procedure( svcGenerateClippedSilkscreen()
    let( (clearance minLen lineWid paramList)
        clearance = utilToDesignUnits(g_Rule_SilkPadClearance)
        minLen    = utilToDesignUnits(g_Rule_SilkMinLineLength)
        lineWid   = utilToDesignUnits(g_Rule_SilkLineWidth)

        ; Configure Allegro Autosilk parameters for TOP & BOTTOM
        paramList = list(
            list("SILKSCREEN_TOP"    t clearance minLen lineWid)
            list("SILKSCREEN_BOTTOM" t clearance minLen lineWid)
        )

        axlDBCreateSymbolAutosilk(paramList)
        repoAppendLog(strcat(g_Out_LogDir "/build.log")
                      sprintf(nil "AUTOSILK | Clearance=%.2fmm MinLen=%.2fmm"
                              g_Rule_SilkPadClearance g_Rule_SilkMinLineLength))
        printf("[SERVICE] Clipped manufacturing silkscreen generated (Clearance: %.2f mm).\n"
               g_Rule_SilkPadClearance)
        t
    )
)
; ==============================================================================
; Service Layer: Text Block Resize Engine
; Equivalent to Spring @Service — pure database/geometry logic, no UI prompts
; ==============================================================================

procedure( svcChangeExistingTextBlock(targetLayer newBlockIdStr)
    let( (allText count orient newText layerName txtStr xy parentDbid logPath)
        ; Convert numeric input (e.g. 3) to string ("3") if needed
        if( numberp(newBlockIdStr) then
            sprintf(newBlockIdStr "%d" newBlockIdStr)
        )

        ; Validate that target Text Block exists in the active design
        if( !axlGetParam(strcat("paramTextBlock:" newBlockIdStr)) then
            printf("[SERVICE ERROR] Text Block %s does not exist in this design.\n" newBlockIdStr)
            return(0)
        )

        ; Phase 1: Query all text objects on visible layers
        axlClearSelSet()
        axlSetFindFilter(
            ?enabled   list("noall" "text")
            ?onButtons list("noall" "text")
        )
        axlAddSelectAll()
        allText = axlGetSelSet()
        axlClearSelSet()

        ; Phase 2: Recreate matching text objects with the new Text Block & delete old
        count = 0
        foreach( txtDbid allText
            if( txtDbid && (targetLayer == "ALL" || upperCase(txtDbid->layer) == upperCase(targetLayer)) then
                layerName  = txtDbid->layer
                txtStr     = txtDbid->text
                xy         = txtDbid->xy
                parentDbid = txtDbid->parent

                orient = make_axlTextOrientation(
                    ?textBlock newBlockIdStr
                    ?rotation  txtDbid->rotation
                    ?mirrored  txtDbid->isMirrored
                    ?justify   txtDbid->justify
                )

                newText = axlDBCreateText(txtStr xy orient layerName parentDbid)

                if( newText then
                    axlDeleteObject(txtDbid)
                    count = count + 1
                )
            )
        )

        ; Force canvas repaint
        axlUIWRedraw(nil)

        ; Append audit log entry
        logPath = strcat(g_Out_LogDir "/build.log")
        repoAppendLog(logPath sprintf(nil "TEXT_CHANGE | Layer=%s | NewBlock=%s | Updated=%d"
                                      targetLayer newBlockIdStr count))
        printf("[SERVICE] Resized %d text objects on %s to Text Block %s.\n"
               count targetLayer newBlockIdStr)
        count
    )
)