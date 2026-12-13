From: Miqi Zhang <tsubakui39@gmail.com>
Subject: [PATCH v2 0/4] platform/x86: Support platform profiles on TIMI
 A29R (TM2127)
Date: Mon, 14 Dec 2026 01:31:54 +0800
Message-Id: <20261214-huaqin-hqwi-tm2127-v2-0-54b6dd89a830@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0Jm7RimgKIr72FYlHakYwSkBdQQ7
 i7g3uVL3n9/gsBeOMA5msDzKEHaZgG1i8A43VSMYhcGFasDKUrQDbqTBl33EuxrReqIWXoycWY
 5N5phGT493+S9Ra/Fj8NQ3tn0a2k1nIS+9Z/tdaTV+3swEsZIZUKZza1NbXmpai2PvWlrKOZ5/
 gIdg0X5xgAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797183126; l=2323;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=M3PaLoCPZ56+LO7RaF3pl8I1FjMtQA0jVg0/h4SKfoM=;
 b=tO/rzvK3DdABIpUJcS4dH25BS9t9K2w+ikNbpvcFAoRfOs93lqWOWKgn3+go1qFSQNV9bgy3Q
 h/thsDzJprLBnOc0/IyTUAWwuxD3gwfmjynzYjFfvMadRzVJeu7R7Pj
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
 drivers/platform/x86/bitland-mifs-wmi.c       | 181 +++++++++++++++-------
 drivers/platform/x86/bitland-mifs-wmi.h       |  24 +++
 drivers/platform/x86/huaqin-hqwi-wmi.c        | 208 ++++++++++++++++++++++++++
 7 files changed, 459 insertions(+), 54 deletions(-)
---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-huaqin-hqwi-tm2127-549c05de8cae

Best regards,
--  
Miqi Zhang <tsubakui39@gmail.com>

