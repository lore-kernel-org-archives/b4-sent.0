From: Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v3 0/3] platform/x86: bitland-mifs-wmi: Add Xiaomi TM2424
 feature support
Date: Mon, 28 Dec 2026 20:09:04 +0800
Message-Id: <20261228-b4-bitland-mifs-tm2424-v3-0-84f407de38f5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGBRMmsC/yXMQQ6CMBBA0auQWTuJDKWiVzEuaDvVMVJJpxoTw
 t0tunyL/xdQzsIKp2aBzG9ReaaKbteAv43pyiihGmhPtiUa0Bl0Uh5jCjhJVCwTGTJoY9eHoz/
 Y1g5Q4zlzlM9vfL78rS93Z1+2G6zrF+DiAD16AAAA
X-Change-ID: 20261228-b4-bitland-mifs-tm2424-6f35d9c76168
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org
Cc: Mingyou Chen <qby140326@gmail.com>, Chris <chris@miget.com>, 
 Qianyou Wu <qianywu@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798459745; l=3469;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=Y07Ha5ZVXVvUuUT4BQn8okY+oMz6SCVnO5Tg2FpA1eQ=;
 b=nuLBHV5Q6syKUCC3UmW68O7jb2xo7X1wy2K9lRp+lMpiZTj7hU/Vhhvacvd5rmn2l54cqIdec
 LR88/vSpQfSAjd94WOtlzkpeV1e4D9sETV79GDOQhSsBFLtwM6dgVG8
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Xiaomi Book Pro 14 2026 (board TM2424, BIOS XMAPT4B0P0A0A),
several Bitland MIFS WMI functions (GPU mode, fan speeds, keyboard
backlight brightness, max fan switch, CPU temperature) are unimplemented
(0xE000 / -EOPNOTSUPP), while function 0x1000 sub-command 0x02 manages
battery charging end thresholds and 0x0A00 sub-command 0x05 controls the
microphone mute LED.

This 3-patch series adds full TM2424 support on top of pdx86/for-next
without altering existing models:

1. Replace unconditional legacy feature registration with a
   supported_features bitmask in struct bitland_mifs_quirks (keeping all
   existing features enabled on legacy models while disabling them on
   tm2424_quirks), hide control sysfs attributes on the event WMI device,
   mark CapsLock events as KE_IGNORE, and let WMI_EVENT_KBD_BRIGHTNESS
   reach the keymap when BITLAND_FEATURE_KBD_LED is unset.
2. Add native battery charge_control_end_threshold support (40%..100%)
   via devm_acpi_battery_hook_register() and
   power_supply_register_extension(), plus depends on ACPI_BATTERY in
   Kconfig.
3. Add native "platform::micmute" LED support with default_trigger set to
   "audio-micmute", suppressing the synthetic 0x21 echo emitted ~150 ms
   after WMAA updates.

Changes in v3 (addressing review feedback from Mingyou Chen):
- Drop "MIFS v1" / "MIFS v2" naming throughout commit messages and
  comments since TM2424 shares the same WMI GUID and data structure.
- Patch 1-3: Replace individual bool capability fields in struct
  bitland_mifs_quirks with a u32 supported_features bitmask matching the
  BITLAND_FEATURE_* convention (keeping BIT(0)..BIT(2) aligned with the
  WUJIE15 PRO HPT series).
- Patch 1: Drop the unnecessary !data NULL check in
  laptop_attr_is_visible() (keeping !data->pp_dev to hide control
  attributes on the event WMI device).
- Patch 2: Update devm_battery_hook_register() to
  devm_acpi_battery_hook_register() for current pdx86/for-next.
- Patch 3: Sort added #include directives alphabetically.

Changes in v2:
- Patch 2: Serialize bitland_charge_limit_get() under data->battery_lock
  across the 80 ms threshold latch sleep in bitland_charge_limit_set().
- Patch 2: Round valid 0..100 percentages to the nearest supported
  threshold (40%..100% in 10% steps) per sysfs-class-power ABI instead of
  returning -EINVAL on intermediate values.
- Patch 3: Replace jiffies with a 64-bit monotonic ktime_get_ns()
  deadline stored in atomic64_t (0 = inactive) and gate echo suppression
  on the mic-mute LED feature flag to eliminate 32-bit INITIAL_JIFFIES /
  wraparound issues.
- Patch 3: Arm the echo suppression deadline inside data->lock right
  before wmidev_invoke_method() and clear it on WMI call failure.

Link: https://lore.kernel.org/r/20261220-bitland-mifs-v2-v2-0-1797729526@gmail.com [v2]
---
Qianyou Wu (3):
      platform/x86: bitland-mifs-wmi: Describe optional features with bitflags
      platform/x86: bitland-mifs-wmi: Support battery charge end threshold
      platform/x86: bitland-mifs-wmi: Support mic-mute LED

 drivers/platform/x86/Kconfig            |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c | 410 +++++++++++++++++++++++++++++---
 2 files changed, 379 insertions(+), 32 deletions(-)
---
base-commit: 47c288728a64eb14e1a8f739bcb6309dcb0173e7
change-id: 20261228-b4-bitland-mifs-tm2424-6f35d9c76168

Best regards,
--  
Qianyou Wu <qianywu@gmail.com>

