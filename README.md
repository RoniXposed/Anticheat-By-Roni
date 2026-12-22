# Anticheat-By-Roni
fuck cheap cheats 
# RoniXposed Anti-Cheat

Open-source PC check for Free Fire emulator matches. Discord: https://discord.gg/V8REkgbsPr

## What it checks
Cheat tool processes, unsigned DLLs in the emulator, unsigned drivers, Defender exclusions,
cleared event logs, ADB, TPM, Secure Boot, Core Isolation, Test Signing, possible DMA hardware.

## Privacy
- Nothing is uploaded and no scanned file or setting is changed.
- It opens the Discord invite in your browser or app when it starts.
- Logs and reports (including player name, match code and PC name) stay in Desktop\RoniXposed_Logs.

## Run
Download the script from Releases, then in PowerShell (Administrator), in the same folder:

    powershell -ExecutionPolicy Bypass -File .\RoniXposed_AntiCheat.ps1

Verify the file: `Get-FileHash .\RoniXposed_AntiCheat.ps1` must match the SHA-256 in the release notes.

## Limits
Basic checks only. A flag is not proof of cheating, and a PASS is not proof of clean play.

## Credits
Made by RoniXposed. Idea inspired by the UN-PC-Check project.
