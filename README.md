# IKEA BILRESA 2-button remote — ZHA / SONOFF Dongle-E workaround

A reproducible, unofficial workaround for a remote that pairs with ZHA in Zigbee mode but does not produce button events. No migration to Zigbee2MQTT, custom quirk installation or firmware update was required in the tested setup.

## Tested setup

- Home Assistant OS with ZHA
- SONOFF ZBDongle-E (USB Dongle Plus V2, EFR32MG21, EZSP)
- IKEA BILRESA two-button remote, model `09B9`, already paired in Zigbee mode
- zigpy SQLite schema v16
- Successful live test: 2026-12-05

Exact Core and coordinator firmware versions were not recorded for this test. Other radios, firmware versions, the scroll-wheel remote and other schema versions are not validated.

## Why this helps

The remote sends group-addressed commands to group 21658 (`0x549A`). On affected Silicon Labs setups these may not reach ZHA. Adding the coordinator to this group in the zigpy database restored event reception in our installation. No lights or switches were added to the group by this procedure. See [bellows issue #708](https://github.com/zigpy/bellows/issues/708) for the upstream discussion and potential future fixes. The original database workaround was reported by **sorgfresser** on July 11, 2026; this repository documents a tested implementation, not a claim of inventing the workaround.

## Prerequisites and backup

> Warning: Editing an internal database is unsupported and can disrupt your Zigbee network. Keep a full HA backup and an untouched copy of the current database. Never publish your own database or network identifiers.

1. Pair the remote in Zigbee mode using ZHA's Add device function. For pairing instructions see the [R00S project](https://github.com/R00S/bilresa-2button-zha-blueprint). This guide assumes pairing has succeeded.
2. In Developer tools → Events, listen to `zha_event`. If button commands already arrive, do not edit the database; proceed to the blueprints below.
3. Verify that direct SSH (not the browser's ingress terminal) works and that you can access `/config` via Samba or another independent file transfer method. The web UI disconnects when Core stops.
4. Create a full backup, then run `ha core stop` in the direct SSH session.
5. Run `ls -lh /config/zigbee.db*`. If WAL or SHM files remain, stop and investigate; do not delete them or replace the database. Once Core is stopped and there are no sidecars, copy `/config/zigbee.db` to a safe location and retain a separate untouched backup.

## Apply the fix

Open a working copy of the stopped database in an SQLite editor (for example [DB Browser for SQLite](https://sqlitebrowser.org/)). Confirm that `groups_v16`, `group_members_v16`, `devices_v16` and `endpoints_v16` are the active schema tables; do not apply this script to a different schema. Run the initial SELECT from [fix_bilresa.sql](fix_bilresa.sql) separately and confirm exactly one row, with the coordinator IEEE matching ZHA network information and endpoint 1. Then execute the remaining statements. The script selects the coordinator by network address zero, preserves an existing group name and avoids duplicate membership. If any SQL error occurs, roll back and discard the working copy. Verify that the membership query shows the coordinator at endpoint 1, integrity_check returns `ok` and foreign_key_check returns no rows. Save/commit changes in the editor and close it; ensure the working copy has no WAL/SHM sidecars either.

The essential change (manual alternative, not additional steps) is:

```sql
INSERT INTO groups_v16 (group_id, name) VALUES (21658, 'BILRESA');
INSERT INTO group_members_v16 (group_id, ieee, endpoint_id)
VALUES (21658, 'YOUR_COORDINATOR_IEEE', 1);
```

Replace the placeholder with your own coordinator IEEE; skip inserts for rows already present. The provided SQL file is preferable because it checks for existing rows.

With Core still stopped, replace `/config/zigbee.db` with the edited working copy, preserving permissions. Run `ha core start`. Do not replace the live database while Core is running, or use an old database copy from before recent network changes.

## Verify events

Listen to `zha_event` in Developer tools → Events, then test each button. The following were captured on the working installation (endpoint 1):

| Action | Cluster | Command / parameter |
| --- | --- | --- |
| Upper short press | 6 | `on` |
| Lower short press | 6 | `off` |
| Upper hold | 8 | `move`, `move_mode: 0` |
| Lower hold | 8 | `move`, `move_mode: 1` |
| Upper release | 8 | `move_up_release` |
| Lower release | 8 | `move_down_release` |

Hold commands repeat; both releases also generated `stop_with_on_off`. On/off attribute updates were also observed. Double presses were not tested. If the events work but device triggers are unavailable, event-based automations or blueprints can be used.

## Community blueprints

Import a blueprint via Settings → Automations & scenes → Blueprints → Import blueprint. Use the original GitHub URL and select your remote. These are independent community projects, linked rather than copied; their compatibility with this exact installation has not been tested here.

- **R00S:** [Generic BILRESA ZHA blueprint](https://github.com/R00S/bilresa-2button-zha-blueprint/blob/main/bilresa_2button_zha.yaml) — arbitrary actions.
- **R00S:** [Dimmable light blueprint](https://github.com/R00S/bilresa-2button-zha-blueprint/blob/main/bilresa_2button_zha_light.yaml) — lighting control.
- **damru:** [IKEA remotes — Control anything](https://github.com/damru/ha-blueprints/blob/main/ikea_remotes_control-anything.yaml) — multi-model alternative. Check hold behavior against your actual events: the tested BILRESA emits `move` in both directions, so mappings expecting `move_with_on_off` for upward hold may require adaptation.

## Rollback and limitations

If ZHA fails to start or other devices behave unexpectedly, stop Core over direct SSH, ensure there are no WAL/SHM files, restore the untouched database backup and start Core again. Use the full HA backup if needed. Retest after future ZHA updates; persistence across upgrades and adding additional remotes have not been independently verified. Once an upstream fix is available, consult its migration guidance rather than blindly removing the group.

## Credits and license

Thanks to sorgfresser and the contributors to [bellows #708](https://github.com/zigpy/bellows/issues/708), R00S (whose project credits Skaronator), and damru. The included documentation and SQL are proposed for release under the MIT license; linked third-party projects retain their own licenses. This is not an official IKEA, SONOFF or Home Assistant project.
