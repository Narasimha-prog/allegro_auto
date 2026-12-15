; ==============================================================================
; Path Configuration (Equivalent to application.properties paths)
; ==============================================================================
defvar( g_Project_Root     "C:/DATA/CADENCE/allegro_auto" )
defvar( g_Data_SMDCatalog  strcat(g_Project_Root "/data/smd_pad_catalog.csv") )
defvar( g_Data_PTHCatalog  strcat(g_Project_Root "/data/pth_pad_catalog.csv") )
defvar( g_Out_PadDir       strcat(g_Project_Root "/output/padstacks") )
defvar( g_Out_SymDir       strcat(g_Project_Root "/output/symbols") )
defvar( g_Out_LogDir       strcat(g_Project_Root "/output/logs") )