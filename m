From: Peter Favrholdt <linux@how.dk>
Subject: [PATCH 0/6] platform/lenovo: Enable ARM64 builds and Lenovo Yoga
 Pro 9 15N1X11 (83SR)
Date: Sun, 27 Dec 2026 16:21:16 +0100
Message-Id: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2OQU7DMBBFrxJ5zSB77MZOhFDvgboY21NqIHFqp
 wGp6t1JWsTySX/em6uoXBJX0TdXUXhJNeVxBfXUiHCi8Z0hxZUFSmwVooUvHvOSgcrQGnC6FkC
 rA+04YieNWO+mwsf0c3e+HR5cL/6Dw7yJ/haFz5c1Nj9mYuBa6R7rm5f/VopME0WIJU+wPZohO
 WkQFgUKvDNoUFreYdif8vdz/Hzd7J4qQ8jDkOa+MTagcxYdtYa9MqzIHa3ufPCtll0MXiqr2Yr
 D7fYLC4tn5w0BAAA=
X-Change-ID: 20261227-lenovo-arm64-83sr-273ca5ed2904
To: Sergio Melas <sergiomelas@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Ike Panhc <ikepanhc@gmail.com>, 
 Henrique de Moraes Holschuh <hmh@hmh.eng.br>, 
 Jackie Dong <xy-jackie@139.com>, Dave Carey <carvsdriver@gmail.com>
Cc: linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 ibm-acpi-devel@lists.sourceforge.net, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384877; l=3769;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=fVEdCYgy+RnTe0pE/a/36+1dLeMa3dPegzC8i/fn6ts=;
 b=cf5Qg93YxYNkyosttyds4jd6StU4X5/wocBqMhEzOtFSrZ+WjOaclgao9V3n1mZEfzQIQm333
 HJ//Eo/5/ZzB5/OrncALDJwiqfc+778nAWGkzxtHt4FMkdhWp0jJ/QG
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Now that ACPI_WMI is architecture-independent and ARM64 FFixedHW FF-A
Direct Req2 (offset 0x2) is in mainline, move the architecture-independent
Lenovo ACPI and WMI laptop drivers out of drivers/platform/x86/lenovo/
into drivers/platform/lenovo/ (mirroring drivers/platform/asus/) and
enable platform features on ARM64 Lenovo laptops such as the Lenovo Yoga
Pro 9 15N1X11 (83SR):

  1. Move drivers/platform/x86/lenovo/ to drivers/platform/lenovo/,
     keeping x86-specific drivers behind X86_PLATFORM_DEVICES.
  2. Support the IDEA4003 ACPI VPC in ideapad-laptop (80% battery
     conservation mode via GBMD/SBMC and WMI input switch events
     including SW_CAMERA_LENS_COVER).
  3. Add IDEA4003 to lenovo-wmi-other's battery hook deconfliction list.
  4. Add an 83SR DMI quirk in lenovo-wmi-other to expose read-only fan1
     and fan2 RPM reporting where LENOVO_FAN_TEST_DATA is omitted.
  5. Probe current thermal mode in lenovo-wmi-gamezone when SMARTFAN_SUP
     (0x2B) returns 0, enabling low-power/balanced/performance profiles.
  6. Support EC-managed tristate/auto WMI keyboard backlight OSD events
     (0x40..0x43) in ideapad-laptop on 83SR.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
Peter Favrholdt (6):
      platform/lenovo: Move Lenovo platform drivers out of drivers/platform/x86
      platform/lenovo: ideapad-laptop: Add support for IDEA4003 ACPI VPC
      platform/lenovo: wmi-other: Add IDEA4003 to battery hook deconfliction list
      platform/lenovo: wmi-other: Expose read-only fan RPM on Yoga Pro 9 15N1X11
      platform/lenovo: wmi-gamezone: Probe thermal mode when SmartFan version query returns 0
      platform/lenovo: ideapad-laptop: Support WMI keyboard backlight OSD events

 Documentation/hwmon/yogafan.rst                    |   2 +-
 MAINTAINERS                                        |  13 +-
 drivers/platform/Kconfig                           |   2 +
 drivers/platform/Makefile                          |   1 +
 drivers/platform/{x86 => }/lenovo/Kconfig          |   6 +-
 drivers/platform/{x86 => }/lenovo/Makefile         |   2 +-
 drivers/platform/{x86 => }/lenovo/ideapad-laptop.c | 131 ++++++++++++++++-----
 drivers/platform/{x86 => }/lenovo/ideapad-laptop.h |   0
 drivers/platform/{x86 => }/lenovo/think-lmi.c      |   0
 drivers/platform/{x86 => }/lenovo/think-lmi.h      |   0
 drivers/platform/{x86 => }/lenovo/thinkpad_acpi.c  |   0
 drivers/platform/{x86 => }/lenovo/wmi-camera.c     |   0
 drivers/platform/{x86 => }/lenovo/wmi-capdata.c    |   0
 drivers/platform/{x86 => }/lenovo/wmi-capdata.h    |   0
 drivers/platform/{x86 => }/lenovo/wmi-events.c     |   0
 drivers/platform/{x86 => }/lenovo/wmi-events.h     |   0
 drivers/platform/{x86 => }/lenovo/wmi-gamezone.c   |  14 ++-
 drivers/platform/{x86 => }/lenovo/wmi-helpers.c    |   0
 drivers/platform/{x86 => }/lenovo/wmi-helpers.h    |   0
 .../{x86 => }/lenovo/wmi-hotkey-utilities.c        |   0
 drivers/platform/{x86 => }/lenovo/wmi-other.c      |  29 ++++-
 drivers/platform/{x86 => }/lenovo/yb9-kbdock.c     |   0
 drivers/platform/{x86 => }/lenovo/ymc.c            |   0
 .../lenovo/yoga-tab2-pro-1380-fastcharger.c        |   0
 drivers/platform/{x86 => }/lenovo/yogabook.c       |   0
 drivers/platform/x86/Kconfig                       |   1 -
 drivers/platform/x86/Makefile                      |   3 -
 27 files changed, 154 insertions(+), 50 deletions(-)
---
base-commit: 47c288728a64eb14e1a8f739bcb6309dcb0173e7
change-id: 20261227-lenovo-arm64-83sr-273ca5ed2904
prerequisite-message-id: <20261227-ideapad-drop-serio-i8042-v1-1-b8424207e52c@how.dk>
prerequisite-patch-id: 881c7e446cbfb8424951b20bec1c080c20b716c4

Best regards,
--  
Peter Favrholdt <linux@how.dk>

