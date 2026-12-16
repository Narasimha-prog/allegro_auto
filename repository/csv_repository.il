; ==============================================================================
; Repository Layer: CSV Data Persistence & Audit Logging
; Equivalent to Spring @Repository / DAO
; ==============================================================================

procedure( repoSplitCSVLine(line)
    let( (cleaned tokens result)
        ; Strip trailing newline or carriage return characters
        cleaned = buildString(parseString(line "\r\n") "")
        tokens = parseString(cleaned ",")
        result = nil
        foreach( tok tokens
            ; Trim leading/trailing spaces around each cell
            result = append1(result buildString(parseString(tok " ") " "))
        )
        result
    )
)

; ------------------------------------------------------------------------------
; Reads SMD Pad Catalog CSV -> Returns list of SMDPadSpec structs
; Expected CSV Header: name,padX,padY,shape
; ------------------------------------------------------------------------------
procedure( repoReadSMDCatalog(csvPath)
    let( (fp line lineNum cols specList padName pX pY pShape)
        fp = infile(csvPath)
        if( !fp then
            printf("[REPO ERROR] Cannot open SMD catalog: %s\n" csvPath)
            nil
        else
            lineNum = 0
            specList = nil
            while( gets(line fp)
                lineNum = lineNum + 1
                ; Skip header row (line 1), empty lines, and '#' comments
                if( lineNum > 1 && strlen(line) > 2 && substring(line 1 1) != "#" then
                    cols = repoSplitCSVLine(line)
                    if( length(cols) >= 3 then
                        padName = nth(0 cols)
                        pX      = atof(nth(1 cols))
                        pY      = atof(nth(2 cols))
                        pShape  = if( length(cols) >= 4 && upperCase(nth(3 cols)) == "CIRCLE" then
                                      'CIRCLE
                                  else
                                      'RECTANGLE
                                  )
                        specList = append1(specList make_SMDPadSpec(
                            ?name  padName
                            ?padX  pX
                            ?padY  pY
                            ?shape pShape
                        ))
                    )
                )
            )
            close(fp)
            printf("[REPO] Loaded %d SMD pad specs from %s\n" length(specList) csvPath)
            specList
        )
    )
)

; ------------------------------------------------------------------------------
; Reads Through-Hole Pad Catalog CSV -> Returns list of PTHPadSpec structs
; Expected CSV Header: drillDia,genSquare,genCircle
; ------------------------------------------------------------------------------
procedure( repoReadPTHCatalog(csvPath)
    let( (fp line lineNum cols specList dDia mkSq mkCir)
        fp = infile(csvPath)
        if( !fp then
            printf("[REPO ERROR] Cannot open PTH catalog: %s\n" csvPath)
            nil
        else
            lineNum = 0
            specList = nil
            while( gets(line fp)
                lineNum = lineNum + 1
                if( lineNum > 1 && strlen(line) > 2 && substring(line 1 1) != "#" then
                    cols = repoSplitCSVLine(line)
                    if( length(cols) >= 1 then
                        dDia  = atof(nth(0 cols))
                        mkSq  = if( length(cols) >= 2 && upperCase(nth(1 cols)) == "FALSE" then nil else t )
                        mkCir = if( length(cols) >= 3 && upperCase(nth(2 cols)) == "FALSE" then nil else t )
                        specList = append1(specList make_PTHPadSpec(
                            ?drillDia     dDia
                            ?ringOversize g_Rule_PTH_RingOversize
                            ?genSquare    mkSq
                            ?genCircle    mkCir
                        ))
                    )
                )
            )
            close(fp)
            printf("[REPO] Loaded %d PTH pad specs from %s\n" length(specList) csvPath)
            specList
        )
    )
)

; ------------------------------------------------------------------------------
; Appends a build status line to the audit log file
; ------------------------------------------------------------------------------
procedure( repoAppendLog(logPath message)
    let( (fp timestamp)
        timestamp = getCurrentTime()
        fp = outfile(logPath "a")
        if( fp then

            fprintf(fp "[%s] %s\n" timestamp message)
            
            close(fp)
            t
        else
            printf("[REPO WARN] Unable to write to log file: %s\n" logPath)
            nil
        )
    )
)