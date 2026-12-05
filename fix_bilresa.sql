-- SPDX-License-Identifier: MIT
-- For zigpy schema v16 only. Stop HA Core and back up the database first.
-- Inspect these results before proceeding; expect one coordinator endpoint 1.
SELECT d.ieee, e.endpoint_id FROM devices_v16 d JOIN endpoints_v16 e
 ON d.ieee=e.ieee WHERE d.nwk=0 AND e.endpoint_id=1;
-- Execute the following block only after confirming the result above.
PRAGMA foreign_keys=ON;
BEGIN IMMEDIATE;
INSERT INTO groups_v16 (group_id, name)
SELECT 21658, 'BILRESA'
WHERE EXISTS (SELECT 1 FROM devices_v16 d JOIN endpoints_v16 e ON d.ieee=e.ieee WHERE d.nwk=0 AND e.endpoint_id=1)
AND NOT EXISTS (SELECT 1 FROM groups_v16 WHERE group_id=21658);
INSERT INTO group_members_v16 (group_id, ieee, endpoint_id)
SELECT 21658, d.ieee, e.endpoint_id FROM devices_v16 d
JOIN endpoints_v16 e ON d.ieee=e.ieee
WHERE d.nwk=0 AND e.endpoint_id=1
AND NOT EXISTS (SELECT 1 FROM group_members_v16 m WHERE m.group_id=21658 AND m.ieee=d.ieee AND m.endpoint_id=e.endpoint_id);
COMMIT;
SELECT * FROM group_members_v16 WHERE group_id=21658;
PRAGMA integrity_check;
PRAGMA foreign_key_check;
