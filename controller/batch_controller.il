; ==============================================================================
; Controller Layer: Batch Padstack Orchestration
; Connects Repository -> Service with zero business logic
; ==============================================================================

axlCmdRegister("buildpads" 'ctrlBuildAllPadsBatch ?cmdType 'general)

procedure( ctrlBuildAllPadsBatch()
    let( (smdList pthList)
        smdList = repoReadSMDCatalog(g_Data_SMDCatalog)
        pthList = repoReadPTHCatalog(g_Data_PTHCatalog)

        if( smdList then svcRunSMDBatch(smdList) )
        if( pthList then svcRunPTHBatch(pthList) )
    )
)