# CLI Reference

```powershell
.\wdt.ps1 <command> [action] [options] [-Json] [-Help]
```

| Command | Actions and options | Needs admin |
|---|---|---|
| `inventory` | `-Category <name>`, `-Problem`, `-Disconnected`, `-Packages` | No |
| `usb` | `-Vendor <text>`, `-Mode <mode>` | No |
| `other` | `-Category <name>` | No |
| `backup` | `create -All` or `create -Package oem12.inf,oem13.inf`; `list`; `verify -Id <id>` | No (`-All` uses DISM when elevated) |
| `restore` | `-Id <id>`, `-Package <folder or oem name>`, `-Install`, `-DryRun`, `-PlanId`, `-Acknowledge`, `-Yes` | To run |
| `install` | `-Path <inf or folder>`, `-Recurse`, `-Install`, `-DryRun`, `-PlanId`, `-Acknowledge`, `-Yes` | To run |
| `cleanup` | no options: list unused candidates; `-Package <names>` previews; `-Execute -PlanId <id>` removes; `-DryRun`, `-Acknowledge`, `-Yes` | To run |
| `health` | | No |
| `report` | `-Type Inventory\|Problems\|Backups\|Installs\|Cleanup\|Health`, `-Format Csv\|Json\|Txt` (default Csv), `-OutPath <folder>`, `-Redact` | No |

## Changing the system

1. Run the command without `-PlanId`. It prints the exact `pnputil` commands and a plan ID and changes nothing.
2. Run it again with `-PlanId <id>` (cleanup also needs `-Execute`). Name every CAUTION item in `-Acknowledge`. For install and restore the name is the full INF path.

`-Yes` skips the plan ID only when every item is SAFE; for cleanup it still needs `-Execute`. If the system or files changed after the preview, the run stops with exit 9.

```powershell
.\wdt.ps1 cleanup -Package oem12.inf
.\wdt.ps1 cleanup -Package oem12.inf -Execute -PlanId 0123456789abcdef
```

## JSON

With `-Json`, standard output is one object: `{ "schemaVersion":1, "success":true, "code":0, "message":"", "rebootRequired":false, "data":[] }`. Usage errors are also JSON.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Success |
| 1 | Unexpected error, or nothing completed |
| 2 | Invalid usage |
| 3 | Administrator required |
| 4 | Target not found |
| 5 | Blocked by safety rules |
| 6 | Not confirmed or cancelled |
| 7 | Partial failure |
| 8 | Verification failed |
| 9 | Plan is stale |
| 10 | Prerequisite or capability missing |
| 3010 | Success, reboot required |
