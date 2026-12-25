# Application Flow

**Status: implemented.**

## Start

Load configuration → delete expired logs → detect elevation → show Dashboard → load inventory in the background → warn if an earlier operation did not finish.

## Navigation

Dashboard, USB Drivers, Other Drivers, Inventory, Backup & Restore, Install, Cleanup, Health, Online Sources, Reports, CLI Console, Settings.

## Change flow (install, restore, cleanup)

```
Select → Build plan → Preview ──dry run──> Done
                         │
                  Confirm? ──no──> Cancelled (logged)
                         │ yes
          Admin? ──no──> Offer restart as administrator
                         │
     Re-read and compare ──changed──> Stop, rebuild plan
                         │
     Export and verify recovery ──fail──> Stop
                         │
     Execute one package at a time → record → summary (and reboot notice)
```

## Other flows

- **Backup:** choose all or selected → check free space → export → hash → write manifest → verify → history entry.
- **Health:** refresh snapshot → evaluate → list findings with reason and suggested official source.
- **Report:** choose type, format, folder → generate → show path.

## Interrupted operations

A log start entry without an end entry is shown as Unfinished and reported when the window opens. A backup without a manifest is shown as incomplete and cannot be restored. After an interrupted change the toolkit re-reads the system and does not resume automatically.

## States

Every data view has loading, empty, error and success states, plus "requires administrator" where relevant.
