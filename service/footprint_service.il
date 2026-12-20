; ==============================================================================
; Service Layer: IPC-7351 Footprint Geometry Builder
; Layers: PACKAGE GEOMETRY/ASSEMBLY_TOP, SILKSCREEN_TOP, PLACE_BOUND_TOP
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

; --- Main Service: Build Footprint + Assembly + Silkscreen + Place Bound ---
; Returns t on success, nil on failure
procedure( svcBuildFootprint(padName leftPins rightPins rowCtrX pitchX
                             bodyW bodyL refDes topPins botPins rowCtrY
                             @optional (origX 0.0) (origY 0.0)
                                       (pitchY 0.0) (padW 0.0) (padL 0.0)
                                       (pkgHeightMax 0.0))
    prog( (extPadX extPadY assyHalfW assyHalfL silkHalfW silkHalfL
           pbHalfW pbHalfL silkW assyW clearance10mil
           pts pId nL nR nT nB i py px yStart xStart
           pbShape textOrient pbPropList)

        ; 1. Convert mil rules to mm (1 mil = 0.0254 mm)
        clearance10mil = 0.254   ; 10 mil gap/extension
        silkW = if( boundp('g_Rule_SilkLineWidth) g_Rule_SilkLineWidth 0.1524 ) ; 6 mil
        assyW = if( boundp('g_Rule_AssyLineWidth) g_Rule_AssyLineWidth 0.127  ) ; 5 mil

        if( pitchY <= 0.0 then
            pitchY = pitchX
        )

        ; 2. Compute half-extents for Assembly Top (Body)
        assyHalfW = bodyW / 2.0
        assyHalfL = bodyL / 2.0

        ; 3. Compute Pad End-to-End Half-Extents (X and Y)
        ;    Uses pad row center + half pad length on each side
        extPadX = rowCtrX + (padL / 2.0)
        extPadY = 0.0

        nL = length(leftPins)
        nR = length(rightPins)
        nT = length(topPins)
        nB = length(botPins)

        ; Check vertical span from Left/Right pin rows
        if( max(nL nR) > 0 then
            extPadY = (((max(nL nR) - 1) * pitchY) / 2.0) + (padW / 2.0)
        )
        ; If 4-side (Quad), compare with Top/Bottom row centers
        if( rowCtrY && rowCtrY > 0.0 then
            extPadY = max(extPadY (rowCtrY + (padL / 2.0)))
        )

        ; 4. Silkscreen Top & Place Bound Top:
        ;    If pads extend outside Assembly, use pad end-to-end span + 10 mil extra
        silkHalfW = max(assyHalfW extPadX) + clearance10mil
        silkHalfL = max(assyHalfL extPadY) + clearance10mil
        pbHalfW   = silkHalfW
        pbHalfL   = silkHalfL

        ; 5. Place Pins (Left, Right, Bottom, Top)
        if( nL > 0 then
            yStart = origY + (((nL - 1) * pitchY) / 2.0)
            for( i 0 (nL - 1)
                if( nth(i leftPins) != "nil" && nth(i leftPins) != "" then
                    py = yStart - (i * pitchY)
                    axlDBCreatePin(padName list((origX - rowCtrX) py) nil 0.0 nil nth(i leftPins))
                )
            )
        )

        if( nR > 0 then
            yStart = origY - (((nR - 1) * pitchY) / 2.0)
            for( i 0 (nR - 1)
                if( nth(i rightPins) != "nil" && nth(i rightPins) != "" then
                    py = yStart + (i * pitchY)
                    axlDBCreatePin(padName list((origX + rowCtrX) py) nil 180.0 nil nth(i rightPins))
                )
            )
        )

        if( nB > 0 && rowCtrY && rowCtrY > 0.0 then
            xStart = origX - (((nB - 1) * pitchX) / 2.0)
            for( i 0 (nB - 1)
                if( nth(i botPins) != "nil" && nth(i botPins) != "" then
                    px = xStart + (i * pitchX)
                    axlDBCreatePin(padName list(px (origY - rowCtrY)) nil 90.0 nil nth(i botPins))
                )
            )
        )

        if( nT > 0 && rowCtrY && rowCtrY > 0.0 then
            xStart = origX + (((nT - 1) * pitchX) / 2.0)
            for( i 0 (nT - 1)
                if( nth(i topPins) != "nil" && nth(i topPins) != "" then
                    px = xStart - (i * pitchX)
                    axlDBCreatePin(padName list(px (origY + rowCtrY)) nil 270.0 nil nth(i topPins))
                )
            )
        )

        ; 6. Draw PACKAGE GEOMETRY / ASSEMBLY_TOP
        pts = svcMakeRectPath(origX origY assyHalfW assyHalfL)
        axlDBCreateLine(pts assyW "PACKAGE GEOMETRY/ASSEMBLY_TOP")

        ; 7. Draw PACKAGE GEOMETRY / SILKSCREEN_TOP (6 mil width, 10 mil beyond max pad/body)
        pts = svcMakeRectPath(origX origY silkHalfW silkHalfL)
        axlDBCreateLine(pts silkW "PACKAGE GEOMETRY/SILKSCREEN_TOP")

        ; 8. Draw PACKAGE GEOMETRY / PLACE_BOUND_TOP (10 mil gap) + PACKAGE_HEIGHT_MAX
        pbShape = axlDBCreateRectangle(
            list(
                list((origX - pbHalfW) (origY - pbHalfL))
                list((origX + pbHalfW) (origY + pbHalfL))
            )
            t
            "PACKAGE GEOMETRY/PLACE_BOUND_TOP"
        )
        if( pbShape && pkgHeightMax > 0.0 then
            pbPropList = list(list("PACKAGE_HEIGHT_MAX" sprintf(nil "%.2f mm" pkgHeightMax)))
            axlDBAddProp(car(pbShape) pbPropList)
            printf("[SERVICE] Set PACKAGE_HEIGHT_MAX = %.2f mm on PLACE_BOUND_TOP\n" pkgHeightMax)
        )

        ; 9. Place RefDes on REF DES / SILKSCREEN_TOP
        if( refDes && refDes != "" then
            textOrient = make_axlTextOrientation(
                ?textBlock if( boundp('g_Rule_SilkRefDesTextBlock) g_Rule_SilkRefDesTextBlock "3" )
                ?rotation 0.0
                ?mirrored nil
                ?justify "center"
            )
            axlDBCreateText(
                refDes
                list(origX (origY + silkHalfL + 1.0))
                textOrient
                "REF DES/SILKSCREEN_TOP"
                nil
            )
        )

        printf("[SERVICE] Footprint built: Assy=%.2fx%.2f | Silk=%.2fx%.2f (W=%.4f) | PB=%.2fx%.2f mm\n"
            (assyHalfW * 2.0) (assyHalfL * 2.0)
            (silkHalfW * 2.0) (silkHalfL * 2.0) silkW
            (pbHalfW * 2.0)   (pbHalfL * 2.0)
        )
        return(t)
    )
)