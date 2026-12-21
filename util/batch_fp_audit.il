; ==============================================================================
; Batch Footprint Audit Tool -> Exports Excel-Ready CSV Report (Actual Values)
; Checks & Reports:
;   1. Pin count, Pad Type (SMD / TH / MIXED), Padstack names, Drill size
;   2. Actual pad dimensions (WxH) for TOP, BOTTOM, DEFAULT INTERNAL
;   3. Actual SOLDERMASK_TOP & PASTEMASK_TOP (WxH) + SM-PM clearance delta
;        - TH pads skip Paste Mask & SM-PM delta (reported as N/A)
;   4. PACKAGE GEOMETRY/ASSEMBLY_TOP & SILKSCREEN_TOP
;   5. Pin 1 Index Mark
;   6. PACKAGE GEOMETRY/PLACE_BOUND_TOP + PACKAGE_HEIGHT_MAX value
;   7. REF DES/ASSEMBLY_TOP & REF DES/SILKSCREEN_TOP
; Command: batch_fp_audit
; File: batch_fp_audit.il
; ==============================================================================

axlCmdRegister("batch_fp_audit" 'svcBatchFpAuditCmd ?cmdType 'interactive)

; --- Helper: Get (width height) of a padstack layer ---
procedure( svcAuditGetPadLayerSize(padId layerName)
    let( (padObj bBox ll ur w h)
        padObj = axlPadstackGetPad(padId layerName "REGULAR")
        if( padObj && padObj->bBox then
            bBox = padObj->bBox
            ll   = car(bBox)
            ur   = cadr(bBox)
            w    = abs(car(ur) - car(ll))
            h    = abs(cadr(ur) - cadr(ll))
            if( w > 0.0 || h > 0.0 then
                list(w h)
            else
                nil
            )
        else
            nil
        )
    )
)

; --- Helper: Format (w h) list as "1.20x0.60" ---
procedure( svcAuditFmtSize(sz)
    if( sz then
        sprintf(nil "%.2fx%.2f" car(sz) cadr(sz))
    else
        "MISSING"
    )
)

; --- Helper: Append unique string to list ---
procedure( svcAuditPushUnique(val lst)
    if( val && !member(val lst) then
        cons(val lst)
    else
        lst
    )
)

; --- Helper: Check if a padstack is Through-Hole (drill > 0) ---
procedure( svcAuditIsThroughHole(padId)
    let( (drill)
        drill = padId->drillDiameter
        if( drill && numberp(drill) && drill > 0.0 then
            drill
        else
            nil
        )
    )
)

; --- Helper: Check if a layer/subclass has any line/shape/text ---
procedure( svcAuditHasSubclassGeom(fullLayer)
    let( (visOld sel found)
        visOld = axlIsVisibleLayer(fullLayer)
        axlVisibleLayer(fullLayer t)
        axlClearSelSet()
        axlSetFindFilter(?enabled list("LINES" "SHAPES" "TEXT") ?onButtons list("LINES" "SHAPES" "TEXT"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        found = nil
        foreach( obj sel
            if( obj->layer == fullLayer then
                found = t
            )
        )
        axlClearSelSet()
        axlVisibleLayer(fullLayer visOld)
        found
    )
)

; --- Helper: Check if a REF DES layer has non-empty RefDes text ---
procedure( svcAuditHasRefDes(fullLayer)
    let( (visOld sel found)
        visOld = axlIsVisibleLayer(fullLayer)
        axlVisibleLayer(fullLayer t)
        axlClearSelSet()
        axlSetFindFilter(?enabled list("TEXT") ?onButtons list("TEXT"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        found = nil
        foreach( obj sel
            if( obj->layer == fullLayer && obj->text && obj->text != "" then
                found = t
            )
        )
        axlClearSelSet()
        axlVisibleLayer(fullLayer visOld)
        found
    )
)

; --- Helper: Check PLACE_BOUND_TOP shape & read PACKAGE_HEIGHT_MAX ---
procedure( svcAuditPlaceBoundTop()
    let( (fullLayer visOld sel hasPb heightVal obj propVal)
        fullLayer = "PACKAGE GEOMETRY/PLACE_BOUND_TOP"
        visOld    = axlIsVisibleLayer(fullLayer)
        axlVisibleLayer(fullLayer t)

        axlClearSelSet()
        axlSetFindFilter(?enabled list("SHAPES") ?onButtons list("SHAPES"))
        axlAddSelectAll()
        sel = axlGetSelSet()

        hasPb     = nil
        heightVal = ""

        foreach( obj sel
            if( obj->layer == fullLayer then
                hasPb = t
                if( obj->prop && obj->prop->PACKAGE_HEIGHT_MAX then
                    propVal = obj->prop->PACKAGE_HEIGHT_MAX
                    heightVal = if( stringp(propVal) propVal sprintf(nil "%L" propVal) )
                )
            )
        )

        axlClearSelSet()
        axlVisibleLayer(fullLayer visOld)
        list(hasPb heightVal)
    )
)

; --- Helper: Check for Pin 1 Index Mark on Assembly Top or Silkscreen Top ---
procedure( svcAuditHasPin1Mark(pins)
    let( (pin1 p1xy p1x p1y layers visList sel found obj bBox cx cy dist)
        pin1 = nil
        foreach( p pins
            if( p->number == "1" then pin1 = p )
        )
        if( !pin1 && pins then pin1 = car(pins) )
        if( !pin1 then return(nil) )

        p1xy = pin1->xy
        p1x  = car(p1xy)
        p1y  = cadr(p1xy)

        layers = list("PACKAGE GEOMETRY/SILKSCREEN_TOP" "PACKAGE GEOMETRY/ASSEMBLY_TOP")
        visList = nil
        foreach( lyr layers
            visList = cons(list(lyr axlIsVisibleLayer(lyr)) visList)
            axlVisibleLayer(lyr t)
        )

        axlClearSelSet()
        axlSetFindFilter(?enabled list("LINES" "SHAPES" "TEXT") ?onButtons list("LINES" "SHAPES" "TEXT"))
        axlAddSelectAll()
        sel = axlGetSelSet()
        found = nil

        foreach( obj sel
            if( member(obj->layer layers) then
                if( obj->objType == "shape" && obj->isFilled then
                    found = t
                )
                if( obj->objType == "text" && obj->text == "1" then
                    found = t
                )
                if( !found && obj->bBox then
                    bBox = obj->bBox
                    cx   = (car(car(bBox)) + car(cadr(bBox))) / 2.0
                    cy   = (cadr(car(bBox)) + cadr(cadr(bBox))) / 2.0
                    dist = sqrt(((cx - p1x) * (cx - p1x)) + ((cy - p1y) * (cy - p1y)))
                    if( dist <= 2.5 then
                        found = t
                    )
                )
            )
        )

        axlClearSelSet()
        foreach( pair visList
            axlVisibleLayer(car(pair) cadr(pair))
        )
        found
    )
)

; --- Audit a Single Open .dra Footprint ---
procedure( svcAuditCurrentDesign(fpFileName)
    let( (dsg pins pinCount padNames pName
          hasPads sawSmd sawTh padTypeStr
          allPass hasAssy hasSilk hasPin1
          pbRes hasPb pbHeightMax hasRefAssy hasRefSilk
          drillVals topVals botVals intVals smVals pmVals deltaVals
          padId drill topSize botSize intSize smSize pmSize
          smW smH pmW pmH dW dH
          remarks status)

        dsg      = axlDBGetDesign()
        pins     = dsg->pins
        pinCount = length(pins)

        hasPads   = (pinCount > 0)
        sawSmd    = nil
        sawTh     = nil
        allPass   = hasPads
        remarks   = nil

        padNames  = nil
        drillVals = nil
        topVals   = nil
        botVals   = nil
        intVals   = nil
        smVals    = nil
        pmVals    = nil
        deltaVals = nil

        if( !hasPads then
            padTypeStr = "NONE"
            remarks    = cons("No pads/pins found" remarks)
        else
            foreach( p pins
                pName = p->definition->name
                padNames = svcAuditPushUnique(pName padNames)
            )
            padNames = reverse(padNames)

            foreach( pName padNames
                padId = axlLoadPadstack(pName)
                if( !padId then
                    allPass   = nil
                    topVals   = svcAuditPushUnique("NOT_FOUND" topVals)
                    smVals    = svcAuditPushUnique("NOT_FOUND" smVals)
                    remarks   = cons(sprintf(nil "Padstack %s not found" pName) remarks)
                else
                    ; 1. TOP copper pad (both SMD & TH)
                    topSize = svcAuditGetPadLayerSize(padId "TOP")
                    topVals = svcAuditPushUnique(svcAuditFmtSize(topSize) topVals)
                    if( !topSize then
                        allPass = nil
                        remarks = cons(sprintf(nil "%s missing TOP pad" pName) remarks)
                    )

                    ; 2. SOLDERMASK_TOP (both SMD & TH)
                    smSize = svcAuditGetPadLayerSize(padId "SOLDERMASK_TOP")
                    smVals = svcAuditPushUnique(svcAuditFmtSize(smSize) smVals)
                    if( !smSize then
                        allPass = nil
                        remarks = cons(sprintf(nil "%s missing SOLDERMASK_TOP" pName) remarks)
                    )

                    ; 3. Through-Hole vs SMD
                    drill = svcAuditIsThroughHole(padId)
                    if( drill then
                        sawTh     = t
                        drillVals = svcAuditPushUnique(sprintf(nil "%.2f" drill) drillVals)

                        botSize = svcAuditGetPadLayerSize(padId "BOTTOM")
                        intSize = svcAuditGetPadLayerSize(padId "DEFAULT INTERNAL")
                        botVals = svcAuditPushUnique(svcAuditFmtSize(botSize) botVals)
                        intVals = svcAuditPushUnique(svcAuditFmtSize(intSize) intVals)

                        if( !botSize then
                            allPass = nil
                            remarks = cons(sprintf(nil "%s (TH) missing BOTTOM pad" pName) remarks)
                        )
                        if( !intSize then
                            allPass = nil
                            remarks = cons(sprintf(nil "%s (TH) missing DEFAULT INTERNAL pad" pName) remarks)
                        )
                        ; Paste mask skipped for standard TH pads
                    else
                        sawSmd = t
                        pmSize = svcAuditGetPadLayerSize(padId "PASTEMASK_TOP")
                        pmVals = svcAuditPushUnique(svcAuditFmtSize(pmSize) pmVals)

                        if( !pmSize then
                            allPass   = nil
                            deltaVals = svcAuditPushUnique("MISSING_PM" deltaVals)
                            remarks   = cons(sprintf(nil "%s (SMD) missing PASTEMASK_TOP" pName) remarks)
                        )
                        if( smSize && pmSize then
                            smW = car(smSize)
                            smH = cadr(smSize)
                            pmW = car(pmSize)
                            pmH = cadr(pmSize)
                            dW  = smW - pmW
                            dH  = smH - pmH
                            deltaVals = svcAuditPushUnique(sprintf(nil "%.2fx%.2f" dW dH) deltaVals)
                            if( !(dW > 0.0 && dH > 0.0) then
                                allPass = nil
                                remarks = cons(sprintf(nil "%s SM(%.2fx%.2f) <= PM(%.2fx%.2f)" pName smW smH pmW pmH) remarks)
                            )
                        )
                    )
                )
            )

            padTypeStr = cond(
                (sawSmd && sawTh "MIXED")
                (sawTh           "TH")
                (sawSmd          "SMD")
                (t               "UNKNOWN")
            )
        )

        ; Check Package Geometry layers
        hasAssy = svcAuditHasSubclassGeom("PACKAGE GEOMETRY/ASSEMBLY_TOP")
        if( !hasAssy then
            allPass = nil
            remarks = cons("Missing PACKAGE GEOMETRY/ASSEMBLY_TOP" remarks)
        )

        hasSilk = svcAuditHasSubclassGeom("PACKAGE GEOMETRY/SILKSCREEN_TOP")
        if( !hasSilk then
            allPass = nil
            remarks = cons("Missing PACKAGE GEOMETRY/SILKSCREEN_TOP" remarks)
        )

        ; Check Pin 1 Index Mark
        hasPin1 = if( hasPads svcAuditHasPin1Mark(pins) nil )
        if( !hasPin1 then
            allPass = nil
            remarks = cons("Missing Pin 1 index mark" remarks)
        )

        ; Check PLACE_BOUND_TOP + PACKAGE_HEIGHT_MAX
        pbRes       = svcAuditPlaceBoundTop()
        hasPb       = car(pbRes)
        pbHeightMax = cadr(pbRes)
        if( !hasPb then
            allPass = nil
            remarks = cons("Missing PACKAGE GEOMETRY/PLACE_BOUND_TOP" remarks)
        else
            if( !pbHeightMax || pbHeightMax == "" then
                allPass = nil
                remarks = cons("Missing PACKAGE_HEIGHT_MAX on PLACE_BOUND_TOP" remarks)
            )
        )

        ; Check REF DES/ASSEMBLY_TOP & REF DES/SILKSCREEN_TOP
        hasRefAssy = svcAuditHasRefDes("REF DES/ASSEMBLY_TOP")
        if( !hasRefAssy then
            allPass = nil
            remarks = cons("Missing REF DES/ASSEMBLY_TOP" remarks)
        )

        hasRefSilk = svcAuditHasRefDes("REF DES/SILKSCREEN_TOP")
        if( !hasRefSilk then
            allPass = nil
            remarks = cons("Missing REF DES/SILKSCREEN_TOP" remarks)
        )

        status = if( allPass "PASS" "FAIL" )

        list(
            fpFileName
            pinCount
            padTypeStr
            if( padNames  buildString(padNames " | ")               "NONE" )
            if( sawTh     buildString(reverse(drillVals) " | ")     "N/A" )
            if( topVals   buildString(reverse(topVals) " | ")       "MISSING" )
            if( sawTh     buildString(reverse(botVals) " | ")       "N/A" )
            if( sawTh     buildString(reverse(intVals) " | ")       "N/A" )
            if( smVals    buildString(reverse(smVals) " | ")        "MISSING" )
            if( sawSmd    buildString(reverse(pmVals) " | ")        "N/A" )
            if( sawSmd    buildString(reverse(deltaVals) " | ")     "N/A" )
            if( hasAssy    "OK" "MISSING" )
            if( hasSilk    "OK" "MISSING" )
            if( hasPin1    "OK" "MISSING" )
            if( hasPb      "OK" "MISSING" )
            if( pbHeightMax != "" pbHeightMax "MISSING" )
            if( hasRefAssy "OK" "MISSING" )
            if( hasRefSilk "OK" "MISSING" )
            status
            if( remarks buildString(reverse(remarks) " ; ") "All checks passed" )
        )
    )
)

; --- Main Batch Audit Loop + Excel CSV Export ---
procedure( svcBatchFpAudit(folderPath)
    let( (files draPath csvPath outPort row total passCnt failCnt)
        if( !isDir(folderPath) then
            printf("[AUDIT ERROR] Folder not found: %s\n" folderPath)
            return(nil)
        )

        csvPath = strcat(folderPath "/footprint_audit_report.csv")
        outPort = outfile(csvPath "w")
        if( !outPort then
            printf("[AUDIT ERROR] Cannot write CSV (close it if open in Excel): %s\n" csvPath)
            return(nil)
        )

        ; Write Excel CSV Header (20 columns)
        fprintf(outPort "Footprint_File,Pin_Count,Pad_Type,Padstack_Names,Drill_Size,Top_Pad,Bot_Pad,Int_Pad,SolderMask_Top,PasteMask_Top,SM_minus_PM,Assembly_Top,Silkscreen_Top,Pin1_Index,PlaceBound_Top,Package_Height_Max,RefDes_Assy,RefDes_Silk,Overall_Status,Remarks\n")

        files   = getDirFiles(folderPath)
        total   = 0
        passCnt = 0
        failCnt = 0

        foreach( f files
            if( rexMatchp("\\.[Dd][Rr][Aa]$" f) then
                total   = total + 1
                draPath = strcat(folderPath "/" f)
                printf("[AUDIT] Checking (%d): %s\n" total f)

                if( axlOpenDesign(?design draPath ?mode "wf" ?noConfirm t) then
                    row = svcAuditCurrentDesign(f)
                    fprintf(outPort "\"%s\",%d,%s,\"%s\",\"%s\",\"%s\",\"%s\",\"%s\",\"%s\",\"%s\",\"%s\",%s,%s,%s,%s,\"%s\",%s,%s,%s,\"%s\"\n"
                        nth(0 row)  nth(1 row)  nth(2 row)  nth(3 row)  nth(4 row)
                        nth(5 row)  nth(6 row)  nth(7 row)  nth(8 row)  nth(9 row)
                        nth(10 row) nth(11 row) nth(12 row) nth(13 row) nth(14 row)
                        nth(15 row) nth(16 row) nth(17 row) nth(18 row) nth(19 row)
                    )
                    if( nth(18 row) == "PASS" then
                        passCnt = passCnt + 1
                    else
                        failCnt = failCnt + 1
                    )
                else
                    failCnt = failCnt + 1
                    fprintf(outPort "\"%s\",0,NONE,\"NONE\",\"N/A\",\"MISSING\",\"N/A\",\"N/A\",\"MISSING\",\"N/A\",\"N/A\",MISSING,MISSING,MISSING,MISSING,\"MISSING\",MISSING,MISSING,FAIL,\"Could not open .dra file\"\n" f)
                )
            )
        )

        close(outPort)

        printf("\n[AUDIT SUMMARY] Folder: %s\n" folderPath)
        printf("  Total .dra audited : %d\n" total)
        printf("  PASS               : %d\n" passCnt)
        printf("  FAIL               : %d\n" failCnt)
        printf("  Excel CSV Report   : %s\n\n" csvPath)

        return(t)
    )
)

; --- Interactive Command Wrapper with Folder Browse Dialog ---
procedure( svcBatchFpAuditCmd()
    let( (defaultDir targetDir)
        defaultDir = "C:/DATA/CADENSE/allegro_auto/output/footprints"
        targetDir  = axlDMDirectoryBrowse(defaultDir nil ?title "Select .dra Folder to Audit")

        if( targetDir && targetDir != "" then
            svcBatchFpAudit(targetDir)
        else
            printf("[AUDIT] Cancelled.\n")
        )
    )
)