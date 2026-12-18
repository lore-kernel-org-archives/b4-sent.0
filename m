From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Subject: [PATCH 0/2] platform: Make platform_profile work without ACPI
Date: Fri, 18 Dec 2026 11:18:08 +0100
Message-Id: <20261218-platform-profile-generic-v1-0-5740bee32e4c@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGAIJWsC/x3MwQqEIBCA4VeJOe+ASkjtqywdRMcaKJUxlkB69
 6Tjd/j/BpWEqcJ3aCD058o5dejPAH5zaSXk0A1GGauNnrDs7oxZDiySI++EK6W+8DjZcZ5t8Eo
 FBz0vQpGvd/1b7vsBxfPIsmoAAAA=
X-Change-ID: 20261218-platform-profile-generic-864996dc00da
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: Len Brown <lenb@kernel.org>, Armin Wolf <W_Armin@gmx.de>, 
 Mario Limonciello <superm1@kernel.org>, Janne Grunau <j@jannau.net>, 
 linux-acpi@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 linux-doc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797589088; l=3081;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=IXBe/CYPp95HqEispCK7ZhD/1avdx6HxgCeKcM+30W8=;
 b=OPtd3NyCEefK/J7PsymStQDJlnYk984dOjrI8hl12wWvYMWbOiyYPQ0T/Yf7q1do/II4qmi3a
 Aph2DaynSjFBevGRMkNWTIdQHa61xyaqBiBOVtA0ckCe4mmaP/kiRs7
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Arm laptops, like the ones with a Snapdragon X1, boot Linux with a
devicetree and without ACPI. Their embedded controllers have fan or
power profiles, and platform_profile is the interface that desktops
use to show and change them. This series makes platform_profile work
on these devices.

platform_profile has a class interface in /sys/class/platform-profile/
since 6.14, and it does not need ACPI. Only the legacy files in
/sys/firmware/acpi/ do. Since commit dd133162c9cf ("ACPI:
platform_profile: Avoid initializing on non-ACPI platforms") the module
refuses to load without ACPI, so laptops that boot with a devicetree
get no platform profiles at all.

When a fix for this was sent in May 2025, the answer was to convert the
driver into a generic one first:
https://lore.kernel.org/all/CAJZ5v0icRdTSToaKbdf=MdRin4NyB2MstUVaQo8VR6-n7DkVMQ@mail.gmail.com/

This series does that. Patch 1 moves the code to drivers/platform/
under a new PLATFORM_PROFILE symbol. ACPI_PLATFORM_PROFILE stays and
selects it, so the drivers that use it need no change. I can convert
them and drop the old symbol in a follow-up if that is preferred.
Patch 2 drops the ACPI dependency and creates the legacy files only
when ACPI is there.

My EC driver for the ASUS Zenbook A14 offers four fan profiles through
platform_profile and is under review:
https://lore.kernel.org/r/20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com
A downstream driver for the Apple silicon Macs carries its own fix for
the same reason, and hid-lenovo moved to KEY_PERFORMANCE because of it
in commit 8599049a9685 ("HID: lenovo: Use KEY_PERFORMANCE instead of
ACPI's platform_profile").

power-profiles-daemon reads the class devices directly since:
https://gitlab.freedesktop.org/upower/power-profiles-daemon/-/commit/f218cdb7584d98ecfd44f3524041ea2d75ed5ae0

Tested on my Zenbook A14 (UX3407QA, Snapdragon X1) booted with a
devicetree. The class device shows up, power-profiles-daemon switches
the profiles, and nothing is created in /sys/firmware/acpi/. Built with
W=1 on arm64 with and without ACPI, and on x86_64 with platform_profile
built in next to amd-pstate.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
Alexandru Marc Serdeliuc (2):
      platform: Move platform_profile out of drivers/acpi
      platform: platform_profile: Work on systems without ACPI

 .../userspace-api/sysfs-platform_profile.rst       |  3 ++
 MAINTAINERS                                        |  2 +
 drivers/acpi/Kconfig                               |  2 +
 drivers/acpi/Makefile                              |  1 -
 drivers/platform/Kconfig                           |  3 ++
 drivers/platform/Makefile                          |  1 +
 drivers/{acpi => platform}/platform_profile.c      | 56 ++++++++++++++++------
 7 files changed, 52 insertions(+), 16 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261218-platform-profile-generic-864996dc00da

Best regards,
-- 
Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>

