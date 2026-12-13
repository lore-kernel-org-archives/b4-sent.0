From: tsubaki39 <tsubakui39@gmail.com>
Subject: [PATCH 0/4] platform/x86: Support platform profiles on TIMI A29R
 (TM2127)
Date: Sun, 13 Dec 2026 19:30:36 +0800
Message-Id: <20261213-huaqin-hqwi-tm2127-v1-0-1b315d8dd4db@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CMBBA4auQWTMJHQSRqxgXtQx0TCjQ8pcQ7
 m6V5bd474DAXjhAnRzgeZUgg4tQaQLGatcxShMNlFGpSOVoFz2JQzttgnNPiu5Y3B4mKxqujGa
 I4ei5lf0/fb4uh+X9YTP/TnCeXwQ2mW92AAAA
X-Change-ID: 20261213-huaqin-hqwi-tm2127-549c05de8cae
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: Armin Wolf <W_Armin@gmx.de>, platform-driver-x86@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hwmon@vger.kernel.org, 
 linux-doc@vger.kernel.org, tsubaki39 <tsubakui39@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797161464; l=2154;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=796YkXGQXQjirhPDmL7gAHFDYy+PCmhboWjyUFml2N4=;
 b=mhv4kvxYfzPZhJZPRiuOy1/VAh+c2gd25US5vIljj6y/HmSfli18j2QdtkqZoRuXiSkNn5/7u
 JgIFpilbEDcAvRLY8/xFP8RxGeHnd+aMYfqc3UTdihWkpIVuMx9JirQ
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
splits the shared MIFS event handler out into mifs-wmi-events, and adds
a huaqin-hqwi-wmi driver for the platform profile interface.

Tested on this laptop on both AC and battery, including profile reads
and writes, Fn+K notifications, Fn+Esc hotkeys, unloading
bitland-mifs-wmi independently, and s2idle suspend/resume (the EC keeps
the selected profile across suspend, so no PM callbacks are needed).

Parts of the initial analysis and drafting were done with AI tools;
everything was reviewed and tested on hardware.

Signed-off-by: tsubaki39 <tsubakui39@gmail.com>
---
tsubaki39 (4):
      platform/x86: bitland-mifs-wmi: Skip platform profile on echoed GET
      platform/x86: bitland-mifs-wmi: Skip echoed hwmon queries
      platform/x86: bitland-mifs-wmi: Split out MIFS WMI events driver
      platform/x86: Add Huaqin HQWI platform profile driver

 Documentation/wmi/devices/bitland-mifs-wmi.rst |   7 +-
 Documentation/wmi/devices/huaqin-hqwi-wmi.rst  |  76 +++++
 MAINTAINERS                                    |   8 +
 drivers/platform/x86/Kconfig                   |  23 +-
 drivers/platform/x86/Makefile                  |   2 +
 drivers/platform/x86/bitland-mifs-wmi.c        | 424 +++++++------------------
 drivers/platform/x86/huaqin-hqwi-wmi.c         | 208 ++++++++++++
 drivers/platform/x86/mifs-wmi-events.c         | 303 ++++++++++++++++++
 drivers/platform/x86/mifs-wmi-events.h         |  24 ++
 9 files changed, 766 insertions(+), 309 deletions(-)
---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-huaqin-hqwi-tm2127-549c05de8cae

Best regards,
--  
tsubaki39 <tsubakui39@gmail.com>

