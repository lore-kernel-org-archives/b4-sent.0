From: Veltos-Core <veltoscore@proton.me>
Subject: [PATCH v5 0/3] HID: hyperx: add HyperX Cloud Stinger Core Wireless
 + 7.1 support
Date: Sat, 19 Dec 2026 23:15:45 +0800
Message-Id: <20261219-hid-hyperx-stinger-v5-0-efea142cfcd5@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33Ny2rDMBQE0F8JWkdBVw/Lyqr/EbLQ46pWIbaRX
 JMQ/O+V040JJsuBmTNPUjAnLOR8eJKMcypp6GtQxwPxne2/kaZQM+GMN8CB0y4F2j1GzHdaplQ
 LmYKQ4Ayg8dKSOhwzxnR/oZfrfy6/7gf9tEpro0tlGvLj9TrD2vt4MANlNLbW6IBoFGu/xjxMQ
 3+6IVkPZr4l1C7BK6HBC+1cAGTmnRBbotklRCWcj62WyBoL4Z2QW0LvErISQkURg/WqAdwSy7L
 8ATPDfySPAQAA
X-Change-ID: 20261212-hid-hyperx-stinger-1341b91e9c4a
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Benjamin Blume <benjaminblume@posteo.de>
Cc: linux-input@vger.kernel.org, Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797693346; l=5145;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=8EL+tN1hTBXG6aVSXL+6hT85w6xYs9lMDcqQLST7bGY=;
 b=IB7qDfHDebqhya0Inm14qKLVpbeqAAFkPXdLpI2/K2bLDNPXwCBHD6ycFk15NFpWbilVWud2K
 fbkKfMdCAxkCW4Gj9fTfWtUh2GgiVUTM7n7LIX35ZNCdnRi9vUIEqIC
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Kingston HyperX Cloud Stinger Core
Wireless + 7.1 headset (0951:170b) to hid-hyperx.

Patch 1/3 prepares hid-hyperx for multiple device types by factoring out
the shared KEY_MICMUTE emission helper and adding device-type dispatch
with no functional change for the existing QuadCast 2 microphone.

Patch 2/3 adds basic support for 0951:170b: vendor flip-to-mute reports
(Report ID 0x65, bit 2) mapped to KEY_MICMUTE, asynchronous wireless
link reports (Report ID 0x64) wired to usb_set_wireless_status(), and
filtering for firmware power-off mute and power-on Consumer Control
glitches.

Patch 3/3 adds POWER_SUPPLY_TYPE_BATTERY reporting via Report ID 0xff
feature polling while the headset is connected, along with CONFIG_PM
suspend/resume support.

Tested on live 0951:170b hardware (Linux 7.3, x86_64): verified sysfs
power_supply reporting (capacity, voltage_now, online/offline
transitions), UPower integration, and PipeWire KEY_MICMUTE toggling.

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
Changes in v5:
- Extract hyperx_stinger_resched_locked() and share it between valid
  zero-voltage replies and out_resched: so repeated 0 mV non-FULL
  responses keep discovery_pending set during bounded 2s retries and
  back off to poll_delay (60s) once HYPERX_STINGER_DISCOVERY_TRIES is
  exhausted.
- Keep discovery_pending set when POWER_ON arrives while battery is
  registered without valid telemetry yet, and recheck discovery_pending
  on the post-cancel hyperx_suspend() -EBUSY rollback path so runtime
  autosuspend cannot drop unvalidated battery polls.
- Only expire mute_pending via boottime timestamps after a real suspend
  in hyperx_resume(); on -EBUSY rollback in hyperx_suspend(), schedule
  mute_work with delay 0 when >= 700 ms elapsed while I/O stayed live.
- Link to v4: https://patch.msgid.link/20261217-hid-hyperx-stinger-v4-0-35f3fdac561e@proton.me

Changes in v4:
- Clear stale miss_count and use retry_delay when connected without valid
  telemetry in out_resched:, and reset discovery_retries to 0 upon
  exhausting discovery retries so runtime autosuspend is never blocked.
- Track initial probe/resume discovery via discovery_pending, reject
  PMSG_IS_AUTO() while pending, clear discovery/retry counters on -ENODEV,
  and pick retry_delay when aborting autosuspend with !battery_valid.
- Request asynchronous runtime resume when 0x64 or 0x65 reports arrive
  after hyperx_suspend(PMSG_AUTO_SUSPEND) before hid_cease_io().
- Expire pre-sleep mute_pending reports across system sleep using
  ktime_get_boottime() instead of firing mute_work with delay 0 on wake.
- Link to v3: https://patch.msgid.link/20261216-hid-hyperx-stinger-v3-0-bcf874e06a1d@proton.me

Changes in v3:
- Keep drvdata->connected synchronized with drvdata->battery_valid when
  0x64 power reports arrive while drvdata->suspended is true, deferring
  wireless/power_supply notifications until resume (or autosuspend abort).
- Add bounded discovery retries on transient non-ENODEV errors while
  drvdata->connected is false during initial probe or post-resume polling.
- Close the hyperx_suspend() window during cancel_delayed_work_sync() by
  rechecking mute_pending/power_notify_pending under drvdata->lock,
  resetting miss_count/discovery_retries across suspend/resume, and
  returning -EBUSY on PMSG_IS_AUTO() during active retry/debounce.
- Treat 0 mV readings with non-full charge status as invalid telemetry
  instead of publishing 0% CRITICAL capacity alongside -ENODATA voltage.
- Link to v2: https://patch.msgid.link/20261215-hid-hyperx-stinger-v2-0-71c37bbd1e09@proton.me

Changes in v2:
- Cancel mute_work and validate a jiffies deadline in
  hyperx_stinger_mute_work() so stale workers cannot emit KEY_MICMUTE
  without deferral after unmute or power-off.
- Initialize USB wireless_status only after hid_hw_open() succeeds in
  hyperx_probe().
- Add a power_gen counter, cancel battery_work on power-off, and check
  removed/suspended before GET_REPORT and notifications so in-flight
  battery polls cannot overwrite concurrent power or PM transitions.
- Clear and cancel pending mute work on poll-detected disconnect.
- Preserve flip-to-mute reports arriving between hid_restart_io() and
  resume(), and return -EBUSY on runtime autosuspend while a mute
  debounce is pending.
- Link to v1: https://patch.msgid.link/20261212-hid-hyperx-stinger-v1-0-f8a97dee9508@proton.me

---
Veltos-Core (3):
      HID: hyperx: prepare driver for additional HyperX audio devices
      HID: hyperx: add HyperX Cloud Stinger Core Wireless + 7.1 mute and link status
      HID: hyperx: add battery reporting for Cloud Stinger Core Wireless + 7.1

 drivers/hid/Kconfig      |  12 +-
 drivers/hid/hid-hyperx.c | 884 +++++++++++++++++++++++++++++++++++++++++++++--
 drivers/hid/hid-ids.h    |   3 +
 3 files changed, 860 insertions(+), 39 deletions(-)
---
base-commit: 563171caffa85d56de59fdf2141d41c1087df0a9
change-id: 20261212-hid-hyperx-stinger-1341b91e9c4a

Best regards,
--  
Veltos-Core <veltoscore@proton.me>

