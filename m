From: John Iliopoulos <jxftw2424@gmail.com>
Subject: [PATCH 0/3] HID: amd_sfh: Fix MP2 v2 cold-boot and companion
 response handling
Date: Sun, 06 Dec 2026 22:24:40 +0200
Message-Id: <20261206-hp-envy-15-eu0xxx-v1-0-1a989fda86e5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQrDIBAF0KsMf50BR6igVyldpHGazMYEpcEiu
 Xsh7wBvoGk1bUg0UPW0ZntBIpkIyzaXVdkyEsE7H8S7wNvBWs4fy4P163rvHOeYYxZ556CYCEf
 Vj/X7fL6u6w+l+Ro1YwAAAA==
X-Change-ID: 20261206-hp-envy-15-eu0xxx-9a9d9d11bd6e
To: Basavaraj Natikar <basavaraj.natikar@amd.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Shyam Sundar S K <Shyam-sundar.S-k@amd.com>, 
 Nehal Shah <nehal-bakulchandra.shah@amd.com>
Cc: Basavaraj Natikar <Basavaraj.Natikar@amd.com>, 
 linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 John Iliopoulos <jxftw2424@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588684; l=2999;
 i=jxftw2424@gmail.com; s=20261206; h=from:subject:message-id;
 bh=cfObVUS+9cfK9Okoa9FV/W84DAaquTLVC+0RFG6QUhA=;
 b=sr4Ta7+JsYpQrkJZHWhzuR4AW4aSucelVGpdWYn4hRd+R+DKHsBZy8olIENTPzTKguzFRG5Vt
 d2dy2m338OiBkgZrOmpNhgOBQ/zOldXI/353ZYrBiORcrlowZ4GpktC
X-Developer-Key: i=jxftw2424@gmail.com; a=ed25519;
 pk=kokTwlnFtTcpG8liv3lGUg+Y2tGGGteb56/A5axd8ps=
X-Endpoint-Received: by B4 Relay for jxftw2424@gmail.com/20261206 with auth_id=1770
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On an HP ENVY x360 Convertible 15-eu0xxx (Ryzen 7 5700U / Lucienne,
BIOS F.18, MP2 1022:15e4), automatic screen rotation fails on cold boot
(accel_3d missing until amd_sfh is reloaded), gyroscope and tablet-mode
detection (amd_sfh_tabletmode) intermittently fail to initialize, and
driver unload/suspend can stall for 10 seconds.

Tracing AMD_P2C_MSG(0)/(1) during sensor enable/disable shows three
underlying bugs in the MP2 v2 command path of amd_sfh_pcie.c:

1. amd_stop_all_sensor_v2() writes uninitialized stack bits in
   cmd_base.ul to AMD_C2P_MSG0.
2. MP2 v2 firmware auto-enables/disables internal companion sensors
   (sid 0x15 with gyroscope sid 0x1; sid 0xd with operating-mode
   sid 0xf) and overwrites the single AMD_P2C_MSG(0) register, causing
   10-second timeouts that drop gyro_3d / amd_sfh_tabletmode or stall
   unload/suspend.
3. On cold boot, MP2 v2 latches the first ENABLE_SENSOR command
   (flipping discovery status from 0 to 3 in AMD_P2C_MSG(1)) but leaves
   AMD_P2C_MSG(0) at 0 until a second C2P doorbell arrives, causing a
   10-second timeout and missing accel_3d.

Rather than adding model-specific DMI quirks, this series fixes the
MP2 v2 command/response handling directly.

Testing & QA (HP ENVY x360 15-eu0xxx, BIOS F.18, on hid/for-7.5/amd-sfh):
- True power-off cold boot: all four sensors (accel_3d, gyro_3d,
  magn_3d, amd_sfh_tabletmode) initialize cleanly in ~3.5 s (2 s
  cold-boot retry + ~1.5 s MP2 completion).
- Warm reboot: all four sensors active; screen rotation (monitor-sensor)
  and SW_TABLET_MODE verified via libinput and Hyprland.
- Suspend/resume (s2idle): 0.166 s device suspend (no 10 s hang) and
  clean sensor resume.
- 20/20 consecutive modprobe -r / modprobe reload cycles passed,
  including verified recovery from a live 0x000d0348 companion-sensor
  overwrite.
- Build & static checks: clean with checkpatch.pl --strict --codespell,
  sparse (W=1 C=1), KCFLAGS=-W, checkstack.pl, and
  CONFIG_AMD_SFH_HID={y,m,n}.

Tooling disclosure (per Documentation/process/generated-content.rst):
An AI coding assistant was used during register diagnosis, patch
drafting, and commit message/cover letter editing. All register traces
and hardware tests were run on the real device, and all code has been
reviewed by the submitter.

Signed-off-by: John Iliopoulos <jxftw2424@gmail.com>
---
John Iliopoulos (3):
      HID: amd_sfh: Zero-initialize cmd_base in amd_stop_all_sensor_v2()
      HID: amd_sfh: Handle MP2 v2 companion sensor response overwrites
      HID: amd_sfh: Re-trigger stalled first MP2 v2 enable command on cold boot

 drivers/hid/amd-sfh-hid/amd_sfh_common.h |  2 +
 drivers/hid/amd-sfh-hid/amd_sfh_pcie.c   | 88 +++++++++++++++++++++++++++++---
 2 files changed, 84 insertions(+), 6 deletions(-)
---
base-commit: a7d5d1e3925598724aa63b64d25c1bbff718b081
change-id: 20261206-hp-envy-15-eu0xxx-9a9d9d11bd6e

Best regards,
-- 
John Iliopoulos <jxftw2424@gmail.com>

