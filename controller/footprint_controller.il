; ==============================================================================
; Controller Layer: 7-Stage Ant-Style IPC-7351 & Footprint Builder Wizard
; Command: fp_wizard
; File: controller_wizard.il
; ==============================================================================

axlCmdRegister("fp_wizard" 'ctrlOpenWizard ?cmdType 'interactive)

g_LastPinPad = nil

; --- Helper: Add a browsed .pad directory to Allegro padpath ---
procedure( ctrlEnsurePadDirInPath(padFile)
    let( (parts fileName padDir curPadPath)
        parts      = parseString(padFile "/\\")
        fileName   = car(last(parts))
        padDir     = substring(padFile 1 (strlen(padFile) - strlen(fileName) - 1))
        curPadPath = axlGetVariable("padpath")
        unless( curPadPath && nindex(curPadPath padDir)
            axlSetVariable("padpath" sprintf(nil "%s %s" (if curPadPath curPadPath "") padDir))
        )
        substring(fileName 1 (strlen(fileName) - 4))
    )
)

; --- Helper: Run Pad/Pin prerequisites unless skipped via checkboxes ---
procedure( ctrlEnsurePrereqs(form)
    prog( (skipPad skipPins isQuad padName pitchX pitchY rowCtrX rowCtrY
           origX origY leftPins rightPins topPins botPins padRot)
        skipPad  = axlFormGetField(form "chk_skip_pad")
        skipPins = axlFormGetField(form "chk_skip_pins")

        if( skipPad then
            printf("[ANT] Stage 1 skipped (chk_skip_pad ON).\n")
        else
            padName = axlFormGetField(form "pad_name")
            if( !axlLoadPadstack(padName) then
                axlFormSetField(form "status_txt"
                    sprintf(nil "ERROR: Pad '%s' not found (Build Pad or check Skip Pad)" padName))
                return(nil)
            )
        )

        if( skipPins then
            printf("[ANT] Stage 2 skipped (chk_skip_pins ON — using live canvas pins).\n")
        else
            isQuad    = axlFormGetField(form "side_4")
            padName   = axlFormGetField(form "pad_name")
            pitchX    = atof(axlFormGetField(form "pitch_x"))
            pitchY    = atof(axlFormGetField(form "pitch_y"))
            rowCtrX   = atof(axlFormGetField(form "row_ctr_x"))
            origX     = atof(axlFormGetField(form "orig_x"))
            origY     = atof(axlFormGetField(form "orig_y"))
            leftPins  = parseString(axlFormGetField(form "left_pins") " ,")
            rightPins = parseString(axlFormGetField(form "right_pins") " ,")
            padRot    = atof(axlFormGetField(form "pad_rot"))
            botPins   = if( isQuad parseString(axlFormGetField(form "bot_pins") " ,") nil )
            topPins   = if( isQuad parseString(axlFormGetField(form "top_pins") " ,") nil )
            rowCtrY   = if( isQuad atof(axlFormGetField(form "row_ctr_y")) nil )
            if( pitchY <= 0.0 then pitchY = pitchX )

            svcTargetPins(padName leftPins rightPins rowCtrX pitchX
                          topPins botPins rowCtrY origX origY pitchY padRot)
        )
        return(t)
    )
)

; --- Wizard Callback ---
procedure( ctrlWizardCallback(form)
    prog( (isIpc isQuad padName fpName pkgType denStr padDir curPadPath
           pitchX pitchY rowCtrX rowCtrY origX origY
           lMin lMax tMin tMax sMin sMax wMin wMax
           manPadW manPadL res bodyW bodyL refDes
           leftPins rightPins topPins botPins
           pkgHeightMax padWOut padLOut padRot fpOk
           padFile basePadName pNum pPad pRot px py nNum)

        case( form->curField

            ("btn_close"
                axlFormClose(form)
                return(t)
            )

            ; Tab 2: Toggle "Same pad as above" for single-pin picker
            ("chk_same_pad"
                if( axlFormGetField(form "chk_same_pad") then
                    when( g_LastPinPad
                        axlFormSetField(form "pad_name" g_LastPinPad)
                        axlFormSetField(form "status_txt" sprintf(nil "Reusing pad: %s" g_LastPinPad))
                    )
                else
                    axlFormSetField(form "status_txt" "Click 'Browse Pad' to pick a different pad.")
                )
            )

            ; Tab 2: Browse a different pad for a single pin
            ("btn_pick_pin_pad"
                padFile = axlDMFileBrowse(nil nil
                    ?optFilters "Padstacks (*.pad)|*.pad|"
                    ?title "Select Padstack for This Pin")
                when( padFile
                    basePadName = ctrlEnsurePadDirInPath(padFile)
                    axlFormSetField(form "pad_name" basePadName)
                    axlFormSetField(form "chk_same_pad" nil)
                    axlFormSetField(form "status_txt" sprintf(nil "Selected pad for pin: %s" basePadName))
                )
            )

            ; Tab 2: Place a single Connect pin live on canvas
            ("btn_place_one_pin"
                pNum = axlFormGetField(form "cur_pin_num")
                pPad = if( axlFormGetField(form "chk_same_pad") && g_LastPinPad
                           g_LastPinPad
                           axlFormGetField(form "pad_name") )
                pRot = atof(axlFormGetField(form "pad_rot"))
                px   = atof(axlFormGetField(form "orig_x"))
                py   = atof(axlFormGetField(form "orig_y"))

                when( svcPlaceOnePinLive(pPad pNum px py pRot)
                    g_LastPinPad = pPad
                    nNum = atoi(pNum)
                    when( nNum > 0
                        axlFormSetField(form "cur_pin_num" sprintf(nil "%d" (nNum + 1)))
                    )
                    axlFormSetField(form "chk_same_pad" t)
                    axlFormSetField(form "status_txt" sprintf(nil "Placed Connect Pin %s (%s)" pNum pPad))
                )
            )

            ; Stage 1: Build Pad & Save to Disk (IPC-7351 Auto or Manual)
            ("btn_pad"
                when( axlFormGetField(form "chk_skip_pad")
                    axlFormSetField(form "status_txt" "Skipped Stage 1: Pad Creation")
                    return(t)
                )

                isIpc   = axlFormGetField(form "mode_ipc")
                padName = axlFormGetField(form "pad_name")
                pkgType = axlFormGetField(form "pkg_type")
                denStr  = axlFormGetField(form "density")
                pitchX  = atof(axlFormGetField(form "pitch_x"))
                padDir  = "C:/DATA/CADENSE/allegro_auto/output/pads"

                if( !isDir(padDir) then createDir(padDir) )
                curPadPath = axlGetVariable("padpath")
                unless( curPadPath && nindex(curPadPath padDir)
                    axlSetVariable("padpath" sprintf(nil "%s %s" (if curPadPath curPadPath "") padDir))
                )

                if( isIpc then
                    if( pitchX <= 0.0 then
                        axlFormSetField(form "status_txt" "ERROR: Pitch X must be > 0")
                        return(nil)
                    )
                    lMin = atof(axlFormGetField(form "l_min"))
                    lMax = atof(axlFormGetField(form "l_max"))
                    tMin = atof(axlFormGetField(form "t_min"))
                    tMax = atof(axlFormGetField(form "t_max"))
                    wMin = atof(axlFormGetField(form "w_min"))
                    wMax = atof(axlFormGetField(form "w_max"))
                    sMin = lMin - (2.0 * tMax)
                    sMax = lMax - (2.0 * tMin)

                    if( sMin <= 0.0 || sMax <= 0.0 then
                        axlFormSetField(form "status_txt" "ERROR: Invalid L/T (S <= 0)")
                        return(nil)
                    )

                    res = svcCalcAndBuildIpc7351Pad(
                        padName pkgType pitchX lMin lMax sMin sMax wMin wMax t denStr
                    )
                    if( res then
                        padWOut = nth(4 res)
                        padLOut = nth(3 res)
                        rowCtrX = nth(5 res)
                        padName = nth(7 res)

                        axlFormSetField(form "pad_name"  padName)
                        axlFormSetField(form "row_ctr_x" sprintf(nil "%.2f" rowCtrX))
                        axlFormSetField(form "man_pad_w" sprintf(nil "%.2f" padWOut))
                        axlFormSetField(form "man_pad_l" sprintf(nil "%.2f" padLOut))

                        if( axlLoadPadstack(padName) then
                            g_LastPinPad = padName
                            axlFormSetField(form "status_txt" sprintf(nil "SAVED & READY: %s.pad" padName))
                            axlFormSetField(form "tabs" "2. Footprint and Assembly")
                        else
                            axlFormSetField(form "status_txt" sprintf(nil "WARN: Built %s.pad, not found in padpath" padName))
                        )
                    else
                        axlFormSetField(form "status_txt" "ERROR: IPC pad build failed")
                    )
                else
                    manPadW = atof(axlFormGetField(form "man_pad_w"))
                    manPadL = atof(axlFormGetField(form "man_pad_l"))

                    if( manPadW <= 0.0 || manPadL <= 0.0 then
                        axlFormSetField(form "status_txt" "ERROR: Manual Pad W and L must be > 0")
                        return(nil)
                    )
                    if( !padName || padName == "" || padName == "AUTO" then
                        padName = sprintf(nil "r_%.0fx%.0f" (manPadW * 100.0) (manPadL * 100.0))
                    )

                    if( svcBuildManualSmdPad(padName manPadW manPadL padDir) then
                        axlFormSetField(form "pad_name" padName)
                        if( axlLoadPadstack(padName) then
                            g_LastPinPad = padName
                            axlFormSetField(form "status_txt" sprintf(nil "SAVED & READY: %s.pad" padName))
                            axlFormSetField(form "tabs" "2. Footprint and Assembly")
                        else
                            axlFormSetField(form "status_txt" sprintf(nil "WARN: Saved %s.pad, not found in padpath" padName))
                        )
                    else
                        axlFormSetField(form "status_txt" "ERROR: Manual pad build failed")
                    )
                )
            )

            ; Stage 2: Pin Placement (Ant Target — Connect Pins)
            ("btn_step_pins"
                when( axlFormGetField(form "chk_skip_pins")
                    axlFormSetField(form "status_txt" "Skipped Stage 2: Pin Placement (using live canvas)")
                    return(t)
                )
                isQuad    = axlFormGetField(form "side_4")
                padName   = axlFormGetField(form "pad_name")
                pitchX    = atof(axlFormGetField(form "pitch_x"))
                pitchY    = atof(axlFormGetField(form "pitch_y"))
                rowCtrX   = atof(axlFormGetField(form "row_ctr_x"))
                origX     = atof(axlFormGetField(form "orig_x"))
                origY     = atof(axlFormGetField(form "orig_y"))
                leftPins  = parseString(axlFormGetField(form "left_pins") " ,")
                rightPins = parseString(axlFormGetField(form "right_pins") " ,")
                padRot    = atof(axlFormGetField(form "pad_rot"))
                botPins   = if( isQuad parseString(axlFormGetField(form "bot_pins") " ,") nil )
                topPins   = if( isQuad parseString(axlFormGetField(form "top_pins") " ,") nil )
                rowCtrY   = if( isQuad atof(axlFormGetField(form "row_ctr_y")) nil )
                if( pitchY <= 0.0 then pitchY = pitchX )

                if( svcTargetPins(padName leftPins rightPins rowCtrX pitchX
                                  topPins botPins rowCtrY origX origY pitchY padRot) then
                    g_LastPinPad = padName
                    axlFormSetField(form "status_txt" "Stage 2 done: PINS ready")
                else
                    axlFormSetField(form "status_txt" "ERROR: Pin placement failed (check padpath)")
                )
            )

            ; Stage 3: Assembly Top (5.0 mil / 0.127 mm)
            ("btn_step_assy"
                unless( ctrlEnsurePrereqs(form) return(nil) )
                origX = atof(axlFormGetField(form "orig_x"))
                origY = atof(axlFormGetField(form "orig_y"))
                bodyW = atof(axlFormGetField(form "body_w"))
                bodyL = atof(axlFormGetField(form "body_l"))
                svcTargetAssembly(origX origY bodyW bodyL)
                axlFormSetField(form "status_txt" "Stage 3 done: ASSEMBLY_TOP (5 mil)")
            )

            ; Stage 4: Silkscreen Top (6.0 mil / 0.1524 mm)
            ("btn_step_silk"
                unless( ctrlEnsurePrereqs(form) return(nil) )
                origX = atof(axlFormGetField(form "orig_x"))
                origY = atof(axlFormGetField(form "orig_y"))
                bodyW = atof(axlFormGetField(form "body_w"))
                bodyL = atof(axlFormGetField(form "body_l"))
                svcTargetSilkscreen(origX origY bodyW bodyL)
                axlFormSetField(form "status_txt" "Stage 4 done: SILKSCREEN_TOP (6 mil)")
            )

            ; Stage 5: Place Bound Top
            ("btn_step_pb"
                unless( ctrlEnsurePrereqs(form) return(nil) )
                origX        = atof(axlFormGetField(form "orig_x"))
                origY        = atof(axlFormGetField(form "orig_y"))
                bodyW        = atof(axlFormGetField(form "body_w"))
                bodyL        = atof(axlFormGetField(form "body_l"))
                pkgHeightMax = atof(axlFormGetField(form "pkg_height_max"))
                svcTargetPlaceBound(origX origY bodyW bodyL pkgHeightMax)
                axlFormSetField(form "status_txt" "Stage 5 done: PLACE_BOUND_TOP")
            )

            ; Stage 6: RefDes
            ("btn_step_refdes"
                unless( ctrlEnsurePrereqs(form) return(nil) )
                origX        = atof(axlFormGetField(form "orig_x"))
                origY        = atof(axlFormGetField(form "orig_y"))
                bodyW        = atof(axlFormGetField(form "body_w"))
                bodyL        = atof(axlFormGetField(form "body_l"))
                pkgHeightMax = atof(axlFormGetField(form "pkg_height_max"))
                refDes       = axlFormGetField(form "refdes")
                svcTargetRefDes(origX origY bodyW bodyL pkgHeightMax refDes)
                axlFormSetField(form "status_txt" "Stage 6 done: REF DES")
            )

            ; Stage 7: Pin 1 Index (6.0 mil line circle, R = 0.10 mm)
            ("btn_step_pin1"
                unless( ctrlEnsurePrereqs(form) return(nil) )
                origX        = atof(axlFormGetField(form "orig_x"))
                origY        = atof(axlFormGetField(form "orig_y"))
                bodyW        = atof(axlFormGetField(form "body_w"))
                bodyL        = atof(axlFormGetField(form "body_l"))
                pkgHeightMax = atof(axlFormGetField(form "pkg_height_max"))
                refDes       = axlFormGetField(form "refdes")
                svcTargetPin1Index(origX origY bodyW bodyL pkgHeightMax refDes)
                axlFormSetField(form "status_txt" "Stage 7 done: PIN 1 INDEX (6 mil, R=0.1)")
            )

            ; Save .dra & Compile .psm
            ("btn_save_fp"
                unless( ctrlEnsurePrereqs(form) return(nil) )
                origX        = atof(axlFormGetField(form "orig_x"))
                origY        = atof(axlFormGetField(form "orig_y"))
                bodyW        = atof(axlFormGetField(form "body_w"))
                bodyL        = atof(axlFormGetField(form "body_l"))
                pkgHeightMax = atof(axlFormGetField(form "pkg_height_max"))
                refDes       = axlFormGetField(form "refdes")
                fpName       = axlFormGetField(form "fp_name")
                padName      = axlFormGetField(form "pad_name")
                fpOk = svcSaveAndCompileFootprint(
                    origX origY bodyW bodyL pkgHeightMax refDes fpName padName
                )
                if( fpOk then
                    axlFormSetField(form "status_txt" sprintf(nil "SAVED: %s.dra & .psm" fpName))
                else
                    axlFormSetField(form "status_txt" "WARN: Check Command log for save/compile errors")
                )
            )
        )
        return(t)
    )
)

; --- Launcher ---
procedure( ctrlOpenWizard()
    prog( (formPath form)
        formPath = "C:/DATA/CADENSE/allegro_auto/ui/ipc_footprint_wizard.form"

        if( !isFile(formPath) then
            printf("[WIZARD ERROR] Form file not found: %s\n" formPath)
            return(nil)
        )

        form = axlFormCreate((gensym) formPath '(e outer) 'ctrlWizardCallback t)
        if( !form then
            printf("[WIZARD ERROR] axlFormCreate failed for: %s\n" formPath)
            return(nil)
        )

        axlFormBuildPopup(form "pkg_pop" list(
            "GULLWING" "JLEAD" "CHIP_GE_0603" "CHIP_LT_0603"
            "MELF" "BOTTOM_ONLY" "LCC_CASTELLATED" "BUTT"
            "INWARD_L" "FLAT_LUG" "FLAT_NO_LEAD" "SO_NO_LEAD"
        ))
        axlFormBuildPopup(form "den_pop" list("A" "B" "C"))
        axlFormBuildPopup(form "rot_pop" list("0" "90" "180" "270"))

        g_LastPinPad = nil

        ; --- Tab 1 Defaults ---
        axlFormSetField(form "mode_ipc"       t)
        axlFormSetField(form "pad_name"       "AUTO")
        axlFormSetField(form "pkg_type"       "GULLWING")
        axlFormSetField(form "density"        g_IPC_DefaultDensity)
        axlFormSetField(form "l_min"          "11.80")
        axlFormSetField(form "l_max"          "12.20")
        axlFormSetField(form "t_min"          "0.80")
        axlFormSetField(form "t_max"          "1.00")
        axlFormSetField(form "w_min"          "0.17")
        axlFormSetField(form "w_max"          "0.27")
        axlFormSetField(form "man_pad_w"      "0.30")
        axlFormSetField(form "man_pad_l"      "1.20")

        ; --- Tab 2 Defaults ---
        axlFormSetField(form "side_2"         t)
        axlFormSetField(form "chk_skip_pad"   nil)
        axlFormSetField(form "chk_skip_pins"  nil)
        axlFormSetField(form "fp_name"        "QFP_050_10x10")
        axlFormSetField(form "pitch_x"        "0.50")
        axlFormSetField(form "pitch_y"        "0.50")
        axlFormSetField(form "row_ctr_x"      "5.40")
        axlFormSetField(form "row_ctr_y"      "")
        axlFormSetField(form "orig_x"         "0.00")
        axlFormSetField(form "orig_y"         "0.00")
        axlFormSetField(form "body_w"         "10.00")
        axlFormSetField(form "body_l"         "10.00")
        axlFormSetField(form "refdes"         "U*")
        axlFormSetField(form "left_pins"      "nil 3 nil")
        axlFormSetField(form "right_pins"     "1 nil 2")
        axlFormSetField(form "bot_pins"       "")
        axlFormSetField(form "top_pins"       "")
        axlFormSetField(form "pkg_height_max" "1.20")
        axlFormSetField(form "pad_rot"        "0")
        axlFormSetField(form "cur_pin_num"    "1")
        axlFormSetField(form "chk_same_pad"   nil)
        axlFormSetField(form "status_txt"     "Idle")

        axlFormDisplay(form)
        return(t)
    )
)