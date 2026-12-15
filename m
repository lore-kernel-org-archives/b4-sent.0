From: Miqi Zhang <tsubakui39@gmail.com>
Subject: [PATCH v3 0/4] platform/x86: Support platform profiles on TIMI
 A29R (TM2127)
Date: Tue, 15 Dec 2026 10:37:49 +0800
Message-Id: <20261215-huaqin-hqwi-tm2127-v3-0-f24c0525c877@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CMBQFf4V0bU0fgMWV/2FclN5KrxGQFlBD+
 HcLblgYl5OcMzORYD3aQI7JRLwdMWDbRJC7hBinm8pShMhEMJFzwSV1g+6woa57Iu1rwcWBZml
 hWAZWGW1JPD68veJrlZ4vXw5DebOmX0zLwmHoW/9eqyNfdn8DI6eM8lLyDBRACuWpqjXe96aty
 RIYxVaR/lSIqMjSMgdQhVaSbRXzPH8APwZauQkBAAA=
X-Change-ID: 20261213-huaqin-hqwi-tm2127-549c05de8cae
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Guenter Roeck <linux@roeck-us.net>, Armin Wolf <W_Armin@gmx.de>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 Miqi Zhang <tsubakui39@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302377; l=2880;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=Y8IGWb49mouo1wFjbImBndyP3tWNO+DUTKv5vU7WyB4=;
 b=znz8dUhP1xbpA4YlD8ra6Bu3i5RVbEfV7I2rzVFUMST4voltZ//fHoMUaf7gZiN77j2wMlh4V
 iUj0KDgdo+TDWdnMc4oyrRhju95dHIzAwDCuRjPl7E2mrGogJw2URAq
X-Developer-Key: i=tsubakui39@gmail.com; a=ed25519;
 pk=7zM5m4NvzHr0rwn6qxLwkStlbQSHVjPH3QS34kFPSQ4=
X-Endpoint-Received: by B4 Relay for tsubakui39@gmail.com/20261212 with auth_id=1857
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the TIMI A29R (board TM2127, BIOS RMATG5B2P0606), bitland-mifs-wmi
registers a broken platform_profile provider and non-working hwmon
sensors because the firmware echoes unsupported MIFS GET queries back
unchanged. Profile switching is handled instead by the Huaqin HQWI WMI
interface (method 9) and EC method FUNR(0x16), while Fn+K notifications
still come through the shared MIFS event device.

This series skips echoed profile and hwmon queries in bitland-mifs-wmi,
exports its event notifier chain, and adds a huaqin-hqwi-wmi driver for
the platform profile interface.

Tested on this laptop on both AC and battery, including profile reads
and writes, Fn+K notifications, Fn+Esc hotkeys, and s2idle
suspend/resume (the EC keeps the selected profile across suspend, so no
PM callbacks are needed).

Parts of the initial analysis and drafting were done with AI tools;
everything was reviewed and tested on hardware.

---
Changes in v3:
- Split the length check and memcmp() in bitland_mifs_query_echoed()
  (Ilpo Järvinen).
- Add an IS_REACHABLE(CONFIG_BITLAND_MIFS_WMI) stub for
  devm_bitland_mifs_register_notifier() in bitland-mifs-wmi.h
  (Mingyou Chen).
- Move the hqwi_get_mode() call out of the declaration in
  hqwi_profile_get() (Ilpo Järvinen).
- Store dev_get_drvdata() in a local variable in hqwi_profile_get() and
  hqwi_profile_set() (Ilpo Järvinen).
- Link to v2: https://patch.msgid.link/20261214-huaqin-hqwi-tm2127-v2-0-54b6dd89a830@gmail.com

Changes in v2:
- Use real name for author, MAINTAINERS, and Signed-off-by tags.
- Drop the separate mifs-wmi-events module and export
  devm_bitland_mifs_register_notifier() directly from bitland-mifs-wmi
  instead, as suggested by Mingyou Chen.
- Add Mingyou Chen's Reviewed-by tags to patches 1 and 2.
- Link to v1: https://patch.msgid.link/20261213-huaqin-hqwi-tm2127-v1-0-1b315d8dd4db@gmail.com

---
Miqi Zhang (4):
      platform/x86: bitland-mifs-wmi: Skip platform profile on echoed GET
      platform/x86: bitland-mifs-wmi: Skip echoed hwmon queries
      platform/x86: bitland-mifs-wmi: Export notifier registration
      platform/x86: Add Huaqin HQWI platform profile driver

 Documentation/wmi/devices/huaqin-hqwi-wmi.rst |  76 ++++++++++
 MAINTAINERS                                   |   9 +-
 drivers/platform/x86/Kconfig                  |  14 ++
 drivers/platform/x86/Makefile                 |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c       | 184 +++++++++++++++-------
 drivers/platform/x86/bitland-mifs-wmi.h       |  33 ++++
 drivers/platform/x86/huaqin-hqwi-wmi.c        | 211 ++++++++++++++++++++++++++
 7 files changed, 474 insertions(+), 54 deletions(-)
---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-huaqin-hqwi-tm2127-549c05de8cae

Best regards,
--  
Miqi Zhang <tsubakui39@gmail.com>

