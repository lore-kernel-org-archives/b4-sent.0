From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Subject: [PATCH 0/8] platform/surface: Surface Book 3 thermal sensors and
 fans, DPTF battery data
Date: Mon, 07 Dec 2026 16:22:06 +0100
Message-Id: <20261207-surface-sb3-dptf-v1-0-491025abc4f8@schellhasconsulting.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAB/PFmsC/yXMOQ6EMAxA0asg11gKYVjEVRBFFofxFIBiQEiIu
 0+A8hX/nyAUmQS67IRIOwvPU0KRZ+C+ZhoJ2SeDVroutGpQthiMIxRbol/WgI0hZ6u2/qjSQ8q
 WSIGPZ9kPr2WzP3Lr/YHr+gOBUO47dAAAAA==
X-Change-ID: 20261207-surface-sb3-dptf-7aecb586403d
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Maximilian Luz <luzmaximilian@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Sebastian Reichel <sre@kernel.org>, 
 Ivor Wanders <ivor@iwanders.net>
Cc: platform-driver-x86@vger.kernel.org, linux-hwmon@vger.kernel.org, 
 linux-pm@vger.kernel.org, 
 Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796656965; l=5322;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=HR9j9vOxhpst0zROWiCXUG4TI+pl1vO4xnjzcr8GDM0=;
 b=bchB6oEO4VZL9ylx/Umx5Tn0WVBTwykdgNupW6pCGEB+30N+CmpWiGDs/lERlerf36nb9ZZ55
 NQFzBzwa9ObDJcflCRlLTSdZE5kH6Z+C8OlV6X6KF/T/sdhAOw5Tx6o
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds two things for Surface devices with a Surface Aggregator
Module (SSAM) EC:

1. Surface Book 3: the thermal sensors and fan speeds of the main
   controller (SAM) and of the base (KIP: nine sensors, two fans) as
   hwmon devices (patches 1-5).

2. The DPTF data of the battery subsystem: the battery data (EC command
   0x53, as request and event) and the adapter rating (command 0x0f), as
   a "dptf" attribute group on the battery and AC devices (patches 6-8).
   ECs that do not support these commands do not answer and the request
   times out, so the drivers only use them on devices that have the new
   "has_dptf" registry property. The commit message of patch 6 lists the
   devices and the evidence for each of them.

User space uses this to reproduce the Windows power management on Linux
(for example the platform power limit from the available input power, or
the base skin temperature that limits the dGPU on the Surface Book 3).

Routing: the registry patches (1, 3, 5, 6) are for platform-drivers-x86,
patches 2 and 4 for hwmon and 7 and 8 for power-supply. There is no
build-time dependency between the subsystems: the registry nodes stay
unbound and the drivers send no new requests until both sides are
present. The registry patches depend on each other textually, so 6
applies on top of 1-5. If it is easier, the hwmon and power-supply
patches could go through pdx86 with an ack; I am happy to split the
series instead if you prefer.

The series is based on pdx86/for-next. It was merged into the
linux-surface downstream kernel in November 2026 after review by
Maximilian Luz, and is part of its releases since 7.3.5-1:
  https://github.com/linux-surface/kernel/pull/190
  https://github.com/linux-surface/kernel/pull/195

Changes compared to that version:
- Patch 6: the Surface Pro 9/10/11 group gets the property in place, and
  Surface Pro 12 (Intel) moves to a group of its own without it. The
  device list includes measurements that testers reported since the
  merge.
- Patches 1 and 5: a note on the 13.5" Surface Book 3.
- Patches 7 and 8: no "dptf" directory on devices without the property
  (SYSFS_GROUP_VISIBLE), the description of the adapter rating without an
  adapter corrected, and KernelVersion 7.5 in the ABI documentation.

Testing:
- On my Surface Book 3 (15", i7-1065G7), as described in the individual
  commit messages, and in daily use with the released linux-surface
  7.3.6-1 kernel: both sets of nine sensors, all three fans and the dptf
  attributes of both batteries and the adapter are present.
- The directory visibility of patches 7 and 8 is newer than that release.
  I checked it with both drivers built for 7.3.6-1 and, for a device
  without the property, with a build looking for another property name.
- Testers reported answers to both DPTF commands on Surface Pro 9 and 10
  through these drivers (linux-surface 7.3.6), and on Surface Pro 7+, 8
  and Laptop 4 (15", Intel) with requests through the SSAM debug device:
  https://github.com/larsschellhas/linux-surface-power/issues
- On the base of this series (pdx86/for-next) it was only built, with
  W=1 after each patch, and checked with checkpatch --strict. It has not
  been booted or run there.
- Not tested: the 13.5" Surface Book 3, which shares the ACPI ID
  (MSHW0117) with the 15" model and therefore gets the same new nodes.
  Its Windows power management configuration reads the same temperature
  sensors. Whether every 13.5" variant has all three fans is not known;
  surface_fan sends nothing at probe, so a missing fan would only affect
  reading that fan1_input.

The analysis, the patches and the changelogs were prepared with the help
of an AI coding assistant (Claude, Anthropic). It also rebased the series
onto pdx86/for-next, resolved the conflict in patch 6 and ran the build
and checkpatch runs. I reviewed every change, and the device tests ran on
my own machine.

---
Lars Schellhas van Kisfeld (8):
      platform/surface: aggregator_registry: Add thermal sensors and fan speed for Surface Book 3
      hwmon: surface_temp: Add support for the KIP thermal sensors
      platform/surface: aggregator_registry: Add base thermal sensors for Surface Book 3
      hwmon: surface_fan: Add support for the KIP fans
      platform/surface: aggregator_registry: Add base fans for Surface Book 3
      platform/surface: aggregator_registry: Add has_dptf property for battery and AC
      power: supply: surface_battery: Add DPTF battery data
      power: supply: surface_charger: Add the adapter rating

 .../ABI/testing/sysfs-class-power-surface          | 106 ++++++++++++
 drivers/hwmon/surface_fan.c                        |   2 +
 drivers/hwmon/surface_temp.c                       |   1 +
 .../platform/surface/surface_aggregator_registry.c | 139 +++++++++++++---
 drivers/power/supply/surface_battery.c             | 177 ++++++++++++++++++++-
 drivers/power/supply/surface_charger.c             |  67 ++++++++
 6 files changed, 460 insertions(+), 32 deletions(-)
---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261207-surface-sb3-dptf-7aecb586403d

Best regards,
--  
Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>

