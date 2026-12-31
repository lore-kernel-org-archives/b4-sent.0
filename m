From: Jiatao Shen <qq2524715857@gmail.com>
Subject: [PATCH v2 0/3] platform/x86: bitland-mifs-wmi: probe optional
 features and add TM2107 EC/ACPI support
Date: Fri, 01 Jan 2027 04:00:12 +0800
Message-Id: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDI3MDQwND3SQT3ZJcI0MDc90yI13DJAMjE2MzsyRTkxQloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loAvq8FknAAAAA=
X-Change-ID: 20270101-b4-tm2107-v2-1b024366b54d
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: Matias Civadda <matias.civadda2342001@gmail.com>, 
 platform-driver-x86@vger.kernel.org, Jiatao Shen <qq2524715857@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798747212; l=4670;
 i=qq2524715857@gmail.com; s=20261231; h=from:subject:message-id;
 bh=QLYA3fo+nVlq5cO7GQWO6hh+fQarUStKb5JehP1clUU=;
 b=H3Rnp9KXTkTzv46OI2oOKX8GXctWvwX0BBBkAdWfIgCXmDAcoAHiM8I0iTSc4smaE6a0CF3ay
 s9pYcI9wfBLA/Tsu+5GfMinOkU3f02f6gscca25kiXwRjvFC9Oomh3F
X-Developer-Key: i=qq2524715857@gmail.com; a=ed25519;
 pk=k8NTtf5jd3wGCxmLoIfVpRGejbu2lFbrCMZrMtodEDY=
X-Endpoint-Received: by B4 Relay for qq2524715857@gmail.com/20261231 with auth_id=2067
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi Mingyou, Ilya, Hans, Ilpo, and Matias,

While testing current mainline drivers/platform/x86/bitland-mifs-wmi.c
(at commit 82fcec964621, including da028623c2a7 "platform/x86:
bitland-mifs-wmi: Fix TM2107 profile handling") on a TIMI Redmi Book Pro
14 2022 (AMD Ryzen 7 6800H, board TM2107, latest official BIOS
RMARB4B0P1111 dated 02/27/2024, EC 1.17 / A28S_P_111), I ran into three
issues addressed by this series:

1. Optional WMI features are exposed unconditionally even when absent
   from firmware, and control sysfs attributes are also exposed on the
   WMI event device (46C93E13-EE9B-4262-8488-563BCA757FEF).
   On RMARB4B0P1111, OemWMISmmCallback.efi only dispatches 0x0800..0x0C00;
   hwmon (0x0D00/0x1600), kbd_backlight (0x1200), kb_mode (0x1000),
   fan_boost (0x1400), and gpu_mode (0x0900 -> EFI_UNSUPPORTED) all fail
   with -EIO or -EOPNOTSUPP. Patch 1/3 probes all six features before
   registering/exposing them, hides control attributes on the event WMI
   device, and fixes laptop_kbd_led_get() returning negative errno as
   enum led_brightness.

2. On RMARB4B0P1111, WMI 0x0800 (WMI_FN_SYSTEM_PER_MODE) does not change
   runtime thermal/power limits and writes UEFI Setup NVRAM on every
   toggle. Disassembly of OemWMISmmCallback.efi + OemODMSmmServiceDriver.efi
   confirms 0xFB00/0x0800 writes offset 0x24F of the Setup NVRAM variable,
   invokes OemOdmSmmService[+0x60] (stubbed to return EFI_UNSUPPORTED),
   ignores the status, and unconditionally returns 0x8000. Meanwhile,
   DSDT + SSDT7 (XMCC2107) implement real runtime thermal profile control
   (15W / 35W / 48W-65W) via EC RAM 0x7E (ERAM.STNM) + EC0.HPTC(mode),
   which Fn+K (_Q24 -> EV20(0x16)) uses. Patch 2/3 adds a dedicated AMD
   TM2107 DMI entry (guarded by RMARB4B0P BIOS prefix + FUNR/HPTC
   presence + FUNR(0x16) == ec_read(0x7e) <= 3 consistency check) above
   the existing TM2107 entry, leaving non-RMARB4B0P variants untouched.

3. On RMARB4B0P1111, WMI 0x1200 (WMI_FN_RGB_KB_BRIGHTNESS) is absent, so
   no keyboard backlight LED is registered and F10 only emits WMI event
   0x05. EC RAM 0x12 low nibble (ERAM.KBBL) controls the backlight
   (off/low/high/auto), while EC firmware (A28S_P_111) disassembly
   confirms bits 4..7 are unused or read-only at runtime. Patch 3/3 adds
   an EC keyboard backlight backend for RMARB4B0P* (guarded by a
   probe-time ACPI KBBL == ec_read(0x12) & 0x0f check) with a
   thinkpad_acpi-style "bitland-kbd-auto" private hardware-control
   trigger and suspend/resume restoration.

@Matias: Could you check whether switching profiles under da028623c2a7
actually changes live APU power limits (or EC[0x7E]) on your TM2107, and
which BIOS version your unit runs?

@Maintainers: Patch 1/3 is independent and can be applied on its own
(I am also aware of Bozhen Peng's recent feature-flag discussion for
bitland-mifs-wmi and am happy to rebase if that lands first). Full
acpidump / ASL snippets for FUNR, HPTC, EV20, _Q24, and KBBL are
available if helpful.

Changes since v1:
- Drop RFC and resend via b4 send (v1 was line-wrapped in transit by
  Gmail, breaking git am / b4 am).
- Patch 1/3: fix laptop_kbd_led_get() returning negative errno as
  enum led_brightness (return LED_OFF on error); add inline comment
  explaining the has_fan_boost fallback.
- Patch 2/3: add missing depends on ACPI_EC in Kconfig; include
  <linux/cleanup.h> and <linux/limits.h> explicitly; replace magic
  numbers with named TM2107_* constants; drop Fixes: da028623c2a7;
  document why STNM requires ec_write().
- Patch 3/3: new patch adding EC keyboard backlight + "bitland-kbd-auto"
  hardware-control trigger support on AMD TM2107.
- Add Google Antigravity (Gemini) AI-assistance disclosure in commit
  messages per Documentation/process/generated-content.rst.

Link: https://lore.kernel.org/platform-driver-x86/CABSrMeiweC7cX2zBoQTMnchR1yZvOKByoin8+s_fvLtRwGND2A@mail.gmail.com/ [v1]

Signed-off-by: Jiatao Shen <qq2524715857@gmail.com>
---
Jiatao Shen (3):
      platform/x86: bitland-mifs-wmi: probe optional WMI features before exposing them
      platform/x86: bitland-mifs-wmi: use EC/ACPI thermal profile backend on TM2107
      platform/x86: bitland-mifs-wmi: add EC keyboard backlight support on TM2107

 drivers/platform/x86/Kconfig            |   2 +
 drivers/platform/x86/bitland-mifs-wmi.c | 556 +++++++++++++++++++++++++++++---
 2 files changed, 510 insertions(+), 48 deletions(-)
---
base-commit: 98540d5e5c12be07ea1ea735db8e9f76a9eb5b51
change-id: 20270101-b4-tm2107-v2-1b024366b54d

Best regards,
--  
Jiatao Shen <qq2524715857@gmail.com>

