From: Ziqiang Xia <xiazq123666@gmail.com>
Subject: [PATCH v5 0/2] platform/x86: Add Emdoor Intel EWMI platform driver
Date: Wed, 16 Dec 2026 05:27:53 -0800
Message-Id: <20261216-emdoor-intel-wmi-rfc-v5-0-a1d558db9ee1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNzU7DMBAE4FepfMbI3nVsmRPvgTj4Z90aNUllh
 7SoyrvjlAOlUsRxpJlvrqxSyVTZy+7KCs255nFooXvasXBww554ji0zEKCllMipj+NYeB4mOvJ
 zn3lJgYM02KHwGJNmbXoqlPLlxr69/+T66T8oTKu1Ng65TmP5uv3Ocu39czFLLng0hkIC1Bb96
 753+fgcxp6tFzPcIbCFQEMwKSdQ2C4BPSJ4j+gNBBtiYvLeiCSUs4+I+kVAqg1ENQRAON1ZYyH
 9QZZl+QYIkrPmmQEAAA==
X-Change-ID: 20261113-emdoor-intel-wmi-rfc-2173530b3df6
To: Armin Wolf <W_Armin@gmx.de>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-hwmon@vger.kernel.org, Ziqiang Xia <xiazq123666@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427674; l=6187;
 i=xiazq123666@gmail.com; s=20261113; h=from:subject:message-id;
 bh=cAbSn2X9aIHKXIp0Bs39PlMUxVMIZyrjpoBUVEMvJcw=;
 b=TGJ8YlhZDl+5MMayzX1IKygvx3fUSXV2A+wjBNldukPu5fAvkUTy5to2n63Jvf4H6oJJ3fU9x
 5sJFHEdoO6DCTfuDdN73y8TClt/BxjcKMhULcsn3+aVeoI8ANdOgG+X
X-Developer-Key: i=xiazq123666@gmail.com; a=ed25519;
 pk=mrJQOUoyemvqamFAwqXZF59Z8eZnI11ZI+BEtDNxq7Q=
X-Endpoint-Received: by B4 Relay for xiazq123666@gmail.com/20261113 with auth_id=1513
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds a pure-WMI Linux platform driver for the Intel EWMI
(\_SB.EWMI) interface found on Emdoor-based Intel laptops, verified on
the MECHREVO Wujie 14 2026 (WUJIE Series-Lark4-LNL, Intel Core Ultra 5
226V Lunar Lake, BIOS EM_LNL326_V1.0.19).

In response to review feedback on RFC v1 regarding direct EC register
access, v2 removes every ec_read() call and every board/BIOS-specific EC
offset so the driver operates strictly through standard ACPI WMI methods
(WMCD and _WED(0xD0)) using wmi_driver / wmidev_invoke_method(), gated
by WMI GUID and WMCD GVER protocol version 1.0.1.0:
- Dual fan tachometers (fan1_input, fan2_input) via hwmon (WMCD GFNS)
- Platform profile (balanced / performance) via WMCD GPFM / SPFM,
  synced with Fn+X hardware profile-switch events
- Read-only touchpad_enabled sysfs attribute via WMCD GTPS (0x03/0x07)
- Sparse keymap input reporting for _WED(0xD0) hotkey events

Notes on firmware quirks and dropped RFC v1 features:
- Legacy WMAA-WMCB methods on this DSDT allocate an 8-byte Local0 inside
  AML and define CreateField(Local0, 0x20, 0x3F, RES3), aborting with
  AE_AML_BUFFER_LIMIT regardless of input buffer size; they are unused.
- EC temperature sensors (TSR1..TSR4) are dropped because TSR2..TSR4 are
  already exposed via int3403_thermal (SEN2..SEN4 under \_SB.IETM) and
  CPU temperature is already covered by coretemp / x86_pkg_temp / TCPU.
- fn_lock / win_lock (EC5D 20 ms mailbox race) and auto_power_on (WMCC
  write-only with EC 0xF5 readback) are dropped so v2 has zero direct EC
  access and zero per-BIOS DMI tables.
- SPFM (0x03/0x0a) arms ZZTT/TIZZ before Notify(IETM, 0x88) and before
  writing EC5F, so an EC scan during the notify can consume a stale EC5F
  and return RTNC=0 without updating PPMD (or return RTNC=1). The driver
  verifies WMCD 0x03/0x09 readback and reissues the absolute mode up to
  3 times using pure WMI calls.
- Sanitized ACPI tables (DSDT + SSDT1..SSDT28, Windows licensing table
  omitted) and decoded ewmi.mof are available at:
  https://gist.github.com/winddd666/8f739d1cab5beb503f606093ade10d65

Signed-off-by: Ziqiang Xia <xiazq123666@gmail.com>
---
Changes in v5:
- ABI doc: use [-X] suffix after the WMI GUID so both default and
  CONFIG_ACPI_WMI_LEGACY_DEVICE_NAMES sysfs paths are covered.
- Move hotkey input device registration and sparse_keymap_report_event()
  into ewmi_method after the 1.0.1.0 protocol version check so all
  interfaces are consistently gated on the verified protocol version,
  removing struct ewmi_event and ewmi_event_probe().
- Link to v4: https://patch.msgid.link/20261214-emdoor-intel-wmi-rfc-v4-0-220a659792f9@gmail.com

Changes in v4 (thanks to Ilpo Järvinen for the review):
- Add explicit <linux/build_bug.h> include for static_assert().
- Return -EIO instead of -EPROTO on unexpected firmware values in
  touchpad_enabled_show() and ewmi_profile_get().
- Return -EINVAL instead of -EOPNOTSUPP for out-of-range hwmon channels
  in ewmi_hwmon_read() and ewmi_hwmon_read_string().
- Deduplicate the profile readback check in ewmi_profile_set() with a
  bounded loop (EWMI_PROFILE_READBACKS).
- Move devm_work_autocancel() after devm_platform_profile_register() in
  ewmi_method_probe() to avoid a teardown use-after-free.
- Rename struct ewmi_event *priv to ev in ewmi_event_probe() and
  ewmi_event_notify() to differentiate it from struct ewmi_method *priv.
- Link to v3: https://patch.msgid.link/20261126-emdoor-intel-wmi-rfc-v3-0-7dfbb70f04a9@gmail.com

Changes in v3 (thanks to Ilpo Järvinen for the detailed review):
- ABI doc: update KernelVersion from 7.4 to 7.5.
- Replace EWMI_FAN_COUNT with ARRAY_SIZE(ewmi_fan_labels) and add explicit
  headers (<linux/array_size.h>, <linux/dev_printk.h>,
  <linux/devm-helpers.h>, <linux/stddef.h>).
- Use __free(kfree) with in-place declaration for the WMCD reply buffer.
- Replace magic numbers (WMCD groups/commands, profile modes, event codes)
  with named defines.
- Switch mutex_init() to devm_mutex_init() and INIT_WORK() to
  devm_work_autocancel() with proper error handling.
- Move version-query error handling inside scoped_guard(mutex, ...).
- Use 1-based retry counter in ewmi_profile_set() to drop + 1 adjustments,
  align ewmi_hwmon_read_string() early-return flow with ewmi_hwmon_read(),
  relocate the profile skip comment, and add blank lines / braces for
  multiline blocks.
- Populate semantic keycodes (KEY_RESERVED, KEY_KBDILLUMTOGGLE, KEY_FN_ESC)
  on KE_IGNORE entries in ewmi_keymap[].
- Link to v2: https://patch.msgid.link/20261123-emdoor-intel-wmi-rfc-v2-0-3f4a03095f2e@gmail.com

Changes in v2:
- Drop RFC prefix.
- Remove all direct ec_read() calls, ACPI_EC dependency, and per-BIOS
  DMI/EC offset tables (drop temp_regs, fn_lock, win_lock, and
  auto_power_on / WMCC driver).
- Keep the driver strictly pure WMI (WMCD + _WED(0xD0)) using WMI GUID
  matching and WMCD GVER (1.0.1.0) protocol version validation.
- Update ABI documentation, Kconfig, and commit descriptions accordingly.
- Link to v1: https://patch.msgid.link/20261113-emdoor-intel-wmi-rfc-v1-0-d77ecf23693b@gmail.com

To: Armin Wolf <W_Armin@gmx.de>
To: Ziqiang Xia <xiazq123666@gmail.com>
To: Hans de Goede <hansg@kernel.org>
To: Ilpo Järvinen <ilpo.jarvinen@linux.intel.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: platform-driver-x86@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-hwmon@vger.kernel.org

---
Ziqiang Xia (2):
      Documentation: ABI: testing: Add emdoor-intel-wmi sysfs ABI
      platform/x86: Add Emdoor Intel EWMI platform driver

 .../ABI/testing/sysfs-bus-wmi-devices-emdoor-ewmi  |   7 +
 MAINTAINERS                                        |   7 +
 drivers/platform/x86/Kconfig                       |  16 +
 drivers/platform/x86/Makefile                      |   1 +
 drivers/platform/x86/emdoor-intel-wmi.c            | 549 +++++++++++++++++++++
 5 files changed, 580 insertions(+)
---
base-commit: 5680519168f65666d2c03cc6ed8fe2b7052aee12
change-id: 20261113-emdoor-intel-wmi-rfc-2173530b3df6

Best regards,
--  
Ziqiang Xia <xiazq123666@gmail.com>

