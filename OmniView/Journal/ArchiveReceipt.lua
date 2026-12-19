local _,ns=...
-- Archive receipt (P5.32). Empty in the published package. After a verified archive run,
-- tools/journal_offload.py replaces this file locally with a plain data table; only then does
-- Journal/Offload.lua remove old journal segments that the archive already holds.
ns.ArchiveReceipt=nil
ns.StorageReceipt=nil
ns.CompanionReads=nil
