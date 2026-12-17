@echo -off
# .194: the BIOS (Supermicro X10DGQ 1.0a) cannot boot NVMe, and it ignores Driver#### options.
# The built-in UEFI Shell runs this script: load the EDK2 NVMe driver from whichever filesystem has it,
# reconnect, then boot the Ubuntu whose ESP carries \EFI\ubuntu\nvme-root.marker (the PNY). Falls back by exiting.
set -v nvloaded 0
for %a in fs0 fs1 fs2 fs3
  if %nvloaded% == 0 then
    if exist %a:\EFI\drivers\NvmExpressDxe.efi then
      load %a:\EFI\drivers\NvmExpressDxe.efi
      set -v nvloaded 1
    endif
  endif
endfor
for %a in fs0 fs1 fs2 fs3
  if %nvloaded% == 0 then
    if exist %a:\NvmExpressDxe.efi then
      load %a:\NvmExpressDxe.efi
      set -v nvloaded 1
    endif
  endif
endfor
# No global "connect -r": it reconnects the SATA controller this script is read from, and the shell then
# stops with "Cannot read from file - Media Changed". "load" already connects the new driver; refresh the map.
map -r
for %b in fs0 fs1 fs2 fs3 fs4 fs5
  if exist %b:\EFI\ubuntu\nvme-root.marker then
    echo Booting Ubuntu from the NVMe on %b
    %b:\EFI\ubuntu\shimx64.efi
  endif
endfor
echo NVMe Ubuntu not found - returning to the firmware boot order
exit
