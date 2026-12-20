From: Qianyou Wu <qianywu@gmail.com>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org
Cc: Mingyou Chen <qby140326@gmail.com>, Chris <chris@miget.com>, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2 0/3] platform/x86: bitland-mifs-wmi: Add MIFS v2 support
 for Xiaomi TM2424
Date: Sun, 20 Dec 2026 09:18:54 +0800
Message-Id: <20261220-bitland-mifs-v2-v2-0-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729534; l=2559;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=XmtJ5vvIsZdXv6LfjrNJA8KqBBYJpIpo4Nb2y6C7BXg=;
 b=KJeHmQI4T54gSRyy/8dYoYJgSRPDn5IlLS2zYju3Zh/+FU8gv4YLHKrrDrHZcW1PJpYDUe/9r
 Em9Q2mDLleWCQ/ZknOBn+Q5Dja11XSLRyQKQKGhEC6VADScX0foUL7n
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Xiaomi Book Pro 14 2026 (board TM2424, BIOS XMAPT4B0P0A0A), the
Bitland MIFS (MiInterface) WMI interface uses MIFS v2 firmware semantics:
several MIFS v1 functions (GPU mode, fan speeds, RGB keyboard backlight,
max fan switch, CPU temperature) are unimplemented (0xE000 /
-EOPNOTSUPP), while function 0x1000 sub-command 0x02 manages battery
charging end thresholds and 0x0A00 sub-command 0x05 controls the
microphone mute LED.

This 3-patch series adds full MIFS v2 support on top of pdx86/for-next
without altering legacy models:

1. Quirk-gate unsupported MIFS v1 sysfs attributes, hwmon, and keyboard
   backlight registration under tm2424_quirks (and hide control sysfs
   attributes on the event WMI device), while marking CapsLock events as
   KE_IGNORE and letting WMI_EVENT_KBD_BRIGHTNESS reach the keymap.
2. Add native battery charge_control_end_threshold support (40%..100%)
   via devm_battery_hook_register() and power_supply_register_extension(),
   plus depends on ACPI_BATTERY in Kconfig.
3. Add native "platform::micmute" LED support with default_trigger set to
   "audio-micmute", suppressing the synthetic 0x21 echo emitted ~150 ms
   after WMAA updates.

Note: This series targets pdx86/for-next, where include/acpi/battery.h
still declares devm_battery_hook_register() (renamed to
devm_acpi_battery_hook_register() in the ACPI tree / linux-next).

Changes in v2:
- Patch 2: Serialize bitland_charge_limit_get() under data->battery_lock
  across the 80 ms threshold latch sleep in bitland_charge_limit_set().
- Patch 2: Round valid 0..100 percentages to the nearest supported
  threshold (40%..100% in 10% steps) per sysfs-class-power ABI instead of
  returning -EINVAL on intermediate values.
- Patch 3: Replace jiffies with a 64-bit monotonic ktime_get_ns()
  deadline stored in atomic64_t (0 = inactive) and gate echo suppression
  on data->quirks->has_micmute_led to eliminate 32-bit INITIAL_JIFFIES /
  wraparound issues.
- Patch 3: Arm the echo suppression deadline inside data->lock right
  before wmidev_invoke_method() and clear it on WMI call failure.

Qianyou Wu (3):
  platform/x86: bitland-mifs-wmi: Quirk-gate unsupported MIFS v1
    features
  platform/x86: bitland-mifs-wmi: Support battery charge end threshold
  platform/x86: bitland-mifs-wmi: Support mic-mute LED on MIFS v2

 drivers/platform/x86/Kconfig            |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c | 398 ++++++++++++++++++++++--
 2 files changed, 367 insertions(+), 32 deletions(-)

-- 
2.56.1


