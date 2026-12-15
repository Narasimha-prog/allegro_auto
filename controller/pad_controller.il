; ==============================================================================
; Controller Layer: Interactive Padstack Commands
; Equivalent to Spring @RestController — delegates all work to padstack_service
; ==============================================================================

axlCmdRegister("recpad" 'ctrlRecpadInteractive ?cmdType 'interactive)
axlCmdRegister("thpair" 'ctrlThpairInteractive ?cmdType 'interactive)

procedure( ctrlRecpadInteractive()
    let( (nameStr lenStr widStr spec)
        nameStr = axlUIPrompt("Padstack Name (e.g. SMD_150X60):" "SMD_150X60")
        lenStr  = axlUIPrompt("Rectangle Length X (mm):" "1.50")
        widStr  = axlUIPrompt("Rectangle Width Y (mm):" "0.60")

        if( nameStr && lenStr && widStr then
            spec = make_SMDPadSpec(
                ?name  nameStr
                ?padX  atof(lenStr)
                ?padY  atof(widStr)
                ?shape 'RECTANGLE
            )
            svcCreateSMDPad(spec)
        )
    )
)

procedure( ctrlThpairInteractive()
    let( (drillStr spec)
        drillStr = axlUIPrompt("Finished Hole / Drill Diameter (mm):" "0.80")

        if( drillStr then
            spec = make_PTHPadSpec(
                ?drillDia     atof(drillStr)
                ?ringOversize g_Rule_PTH_RingOversize
                ?genSquare    t
                ?genCircle    t
            )
            svcCreatePTHPair(spec)
        )
    )
)