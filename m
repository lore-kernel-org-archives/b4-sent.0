From: Veltos-Core <veltoscore@proton.me>
Subject: [PATCH v3 0/3] HID: hyperx: add HyperX Cloud Stinger Core Wireless
 + 7.1 support
Date: Wed, 16 Dec 2026 11:46:01 +0800
Message-Id: <20261216-hid-hyperx-stinger-v3-0-bcf874e06a1d@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBQFr0K6tqa/gFBX3sO4gPZrayIlbW0gh
 Lvb4oaFcTnJvHkL8egMenIuFuIwGm/skKA8FETqbnggNSox4YyfgAOn2iiq5xHdRH0wSXAUygp
 6AShk1ZE0HB3ezbRFr7cv+3f/RBlyKRva+GDdvL1GyN7fgwiU0XvbiUYhipq1l9HZYIfjC0k+i
 HyfqH8meEo0IMum7xUgE/vEuq4fxWDVpAkBAAA=
X-Change-ID: 20261212-hid-hyperx-stinger-1341b91e9c4a
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Benjamin Blume <benjaminblume@posteo.de>
Cc: linux-input@vger.kernel.org, Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797392762; l=3429;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=hL6Inm3jlH/IA/Guy8cdNfCD1S9+lCxCNl8lfH5nJ1c=;
 b=wzgf9URTqr5NZI8m1C3aIhyve6vx6mJkc++RfsRwJmSEKxD4j+2JSum6SuHbOg+aysrKhfj/0
 /iLzvJai5lfCS1iDkegFurUs+qxX39Lx/9P+YkJ6kLxfmMv6RqdY9Pb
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
 drivers/hid/hid-hyperx.c | 791 +++++++++++++++++++++++++++++++++++++++++++++--
 drivers/hid/hid-ids.h    |   3 +
 3 files changed, 767 insertions(+), 39 deletions(-)
---
base-commit: 563171caffa85d56de59fdf2141d41c1087df0a9
change-id: 20261212-hid-hyperx-stinger-1341b91e9c4a

Best regards,
--  
Veltos-Core <veltoscore@proton.me>

