From: Nomophobia <contact@nomoworx.com>
Subject: [PATCH v2 0/2] HID: logitech-headset: add G325 LIGHTSPEED and full
 battery status
Date: Tue, 29 Dec 2026 14:59:52 +0200
Message-Id: <20261229-logitech-g325-v2-0-789a06b9137f@nomoworx.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDXRoRKuIhaMUSOCtIhE3F2xf
 Iv/L/DshD2U0QWOD/GyzAEYR0BDM1tW0gUDJphrxEJNi5WNaVA2RaMSNqRNpqnLEUKzOu7l/H5
 V/dvv7ci0vRO47wfzOmc5cQAAAA==
X-Change-ID: 20261229-logitech-g325-0e5c1541cd62
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: =?utf-8?q?Filipe_La=C3=ADns?= <lains@riseup.net>, 
 =?utf-8?q?M=C3=A9ven_Car?= <meven@kde.org>, Michael Neys <michael@neys.be>, 
 linux-input@vger.kernel.org, Nomophobia <contact@nomoworx.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549192; l=1837;
 i=contact@nomoworx.com; s=20261226; h=from:subject:message-id;
 bh=iLunkrhR/OWC101Ng5tpPGRBbP0yZVZISN2IQZDie1Y=;
 b=/LVP1oysgLIRL3NiEo1zVA2nEedSInN0XA8CBsBkU4/HcQJLwbCktvzMpAgT7N/mEJfWd0kw8
 gFMDMAYGxlBBmgrBl3dOY5J4haU7M/yOpH/gzMW7cdmlOhZkdhJ9APO
X-Developer-Key: i=contact@nomoworx.com; a=ed25519;
 pk=hQvTQc7WNSrJe3vY0txgvhr+orcqicepfVlWPN4L5S4=
X-Endpoint-Received: by B4 Relay for contact@nomoworx.com/20261226 with auth_id=1999
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds battery reporting support for the Logitech G325 LIGHTSPEED
wireless headset (046d:0b21) on top of Michael Neys's PRO X3 LIGHTSPEED
series, and reports POWER_SUPPLY_STATUS_FULL when a headset returns battery
state 0x03.

Based on:
https://lore.kernel.org/linux-input/20261224-pro-x3-v2-1-be4bc7b52ed8@neys.be/

Companion systemd hwdb entry (merged):
https://github.com/systemd/systemd/pull/45641

Changes in v2:
- Rebased on top of Michael Neys's PRO X3 LIGHTSPEED v2 patch, using the
  model table and validated enum index in driver_data (fixes new_id safety).
- Changed the G325 battery request length byte from 0x0b to 0x08 (verified
  on physical G325 hardware).
- Read the 1%-resolution battery level from byte 11 (same offset as PRO X 2
  and PRO X3) and included raw request/discharging/charging/full frames in
  the commit message showing bytes 11 and 12 differing (0x36 vs 0x32).
- Listed G325 LIGHTSPEED in the drivers/hid/Kconfig help text.
- Split battery state 0x03 -> POWER_SUPPLY_STATUS_FULL into patch 2/2 and
  noted that it applies to all models handled by the driver.
- Moved the AI assistant disclosure into the commit messages (Assisted-by).
- Link to v1: https://lore.kernel.org/r/20261226-logitech-g325-v1-1-8e16bf170248@nomoworx.com

---
Nomophobia (2):
      HID: logitech-headset: add the G325 LIGHTSPEED
      HID: logitech-headset: report full status for battery state 0x03

 drivers/hid/Kconfig                |  1 +
 drivers/hid/hid-ids.h              |  1 +
 drivers/hid/hid-logitech-headset.c | 46 +++++++++++++++++++++++++++++---------
 3 files changed, 38 insertions(+), 10 deletions(-)
---
base-commit: 10db3a465715ab2cc7a65ea744918cf996b6b72a
change-id: 20261229-logitech-g325-0e5c1541cd62

Best regards,
--  
Nomophobia <contact@nomoworx.com>

