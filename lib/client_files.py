#!/usr/bin/env python3
"""Copy the client answer file and first-boot script out of the kit's own setup.exe, and fit them to KVM.

Usage: client_files.py SETUP.EXE OUTDIR     writes unattend.xml and Configure-Client.ps1

Stops if any expected text is missing, so a changed kit can't produce a half-working client.
"""
import os
import sys
import xml.dom.minidom

setup, out = sys.argv[1:3]
text = open(setup, 'rb').read().decode('utf-8', 'replace').replace('\r', '')


def between(start, end, after=0):
    i = text.find(start, after)
    j = text.find(end, i)
    if i < 0 or j < 0:
        sys.exit(f"{setup}: can't find the client setup files; this kit version isn't supported yet")
    return text[i:j], j


def swap(s, old, new):
    if old not in s:
        sys.exit(f"{setup}: expected text not found ({old[:60]}...); this kit version isn't supported yet")
    return s.replace(old, new)


answer, end = between('<?xml version="1.0" encoding="utf-8"?>\n<unattend', '"@ | Out-File $ApplyPath\\Windows\\Panther\\unattend.xml')
script, _ = between('[cmdletbinding()]', "'@ | Out-File $ApplyPath\\Windows\\Panther\\Configure-Client.ps1", end)

# setup.exe fills these in while it runs. Pacific matches the lab servers and the VM clock.
answer = swap(answer, '$([System.Timezone]::CurrentTimezone.StandardName)', 'Pacific Standard Time')
i = answer.find('$( if (')
j = answer.find('} )', i)
if i < 0 or j < 0:
    sys.exit(f"{setup}: the first-run screen settings changed; this kit version isn't supported yet")
answer = (answer[:i] + '<HideLocalAccountScreen>true</HideLocalAccountScreen>'
          '<HideOnlineAccountScreens>true</HideOnlineAccountScreens>'
          '<HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>' + answer[j + 3:])

# The parent disk has no Panther folder; Windows also looks for an answer file in Sysprep.
panther, sysprep = 'c:\\windows\\panther\\Configure-Client.ps1', 'c:\\windows\\system32\\sysprep\\Configure-Client.ps1'
answer, script = swap(answer, panther, sysprep), swap(script, panther, sysprep)

# Hyper-V tells a guest its VM name; KVM doesn't, so the name travels in the serial number.
script = swap(script, "$NewComputerName = get-itemProperty 'hklm:\\Software\\Microsoft\\Virtual Machine\\Guest\\Parameters'"
              " | % { $_.VirtualMachineName -split '-' } | Select -last 1",
              '$NewComputerName = (Get-CimInstance Win32_BIOS).SerialNumber.Trim()')

if '$(' in answer:
    sys.exit(f"{setup}: the answer file has settings this script doesn't know; this kit version isn't supported yet")
xml.dom.minidom.parseString(answer)
for name, body in (('unattend.xml', answer), ('Configure-Client.ps1', script)):
    with open(os.path.join(out, name), 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(body)
