From: Qianyou Wu <qianywu@gmail.com>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org
Cc: Mingyou Chen <qby140326@gmail.com>, Chris <chris@miget.com>, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH RESEND 0/3] platform/x86: bitland-mifs-wmi: Add MIFS v2
 support for Xiaomi TM2424
Date: Thu, 17 Dec 2026 15:45:07 +0800
Message-Id: <20261217-bitland-mifs-v2-resend-0-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493513; l=2015;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=89Q1BQqSPyFa0oLNInt2j2dqxf2OxZ8QmcM9eKdJ9T8=;
 b=cD7OcbzCr0oWIVdIZxjFeU+1RtlVrt8zcDeX7POdWAWOyJ0zQJZ9tbZW9/rxtg4wo9CE/7KTo
 aWoZ40NftVOCUFO4lDgoi3I4n8RRT8H7MvitjCMraeecC1Fpn59VamO
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

[RESEND: Resending the complete series cleanly via b4 web submission;
patches 1/3-3/3 were rejected by Gmail outbound filtering on the first
attempt. No code changes.]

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

Tested on Xiaomi Book Pro 14 2026 (TM2424): verified clean sysfs/hwmon/led
exposure, 40%-100% battery charge limit reads/writes, and ALSA ctl-led
audio-micmute trigger toggling without echo oscillation.

Qianyou Wu (3):
  platform/x86: bitland-mifs-wmi: Quirk-gate unsupported MIFS v1
    features
  platform/x86: bitland-mifs-wmi: Support battery charge end threshold
  platform/x86: bitland-mifs-wmi: Support mic-mute LED on MIFS v2

 drivers/platform/x86/Kconfig            |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c | 357 ++++++++++++++++++++++--
 2 files changed, 330 insertions(+), 28 deletions(-)

-- 
2.56.1


