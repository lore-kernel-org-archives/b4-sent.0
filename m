From: Veltos-Core <veltoscore@proton.me>
Subject: [PATCH 0/3] HID: hyperx: add HyperX Cloud Stinger Core Wireless +
 7.1 support
Date: Sat, 12 Dec 2026 20:04:25 +0800
Message-Id: <20261212-hid-hyperx-stinger-v1-0-f8a97dee9508@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAyF4atI1gaaUQrjVcSFjrGTLlQSWywyd
 3esyw/e+w8wVmGDpjhA+Ssmy5xBZQEh9vOLUcZscA/3JEcOo4wYfyvrjrZJHihSVdPgiX2oe8j
 HVXmS/R9tu9v2Gd4ctqsEKZ1wLcaKdgAAAA==
X-Change-ID: 20261212-hid-hyperx-stinger-1341b91e9c4a
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Benjamin Blume <benjaminblume@posteo.de>
Cc: linux-input@vger.kernel.org, Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797077067; l=1698;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=qVOjNlpHZ5Hf2ehYP+OAibuzJ1aQ8wHSSwQI1I4ZVq4=;
 b=OyVKBmLdTopnAoWvfGohPHth0zQCAgN2wP9uR7Y2Hv67MlLnKL93plJK0MwLuQ+Gfx507H+xn
 0nqG0Q2WO8JCJMiZAtuMG/rEI1j7X+h9AgnM+646RKccAFgRu+O8u26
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
Veltos-Core (3):
      HID: hyperx: prepare driver for additional HyperX audio devices
      HID: hyperx: add HyperX Cloud Stinger Core Wireless + 7.1 mute and link status
      HID: hyperx: add battery reporting for Cloud Stinger Core Wireless + 7.1

 drivers/hid/Kconfig      |  12 +-
 drivers/hid/hid-hyperx.c | 666 ++++++++++++++++++++++++++++++++++++++++++++---
 drivers/hid/hid-ids.h    |   3 +
 3 files changed, 642 insertions(+), 39 deletions(-)
---
base-commit: 563171caffa85d56de59fdf2141d41c1087df0a9
change-id: 20261212-hid-hyperx-stinger-1341b91e9c4a

Best regards,
--  
Veltos-Core <veltoscore@proton.me>

