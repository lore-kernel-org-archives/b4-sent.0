From: Shivam Kalra <shivamkalra98@zohomail.in>
Date: Tue, 22 Dec 2026 02:29:06 +0530
Subject: [PATCH] drm/nouveau/disp: Ignore ACPI_VIDEO_NOTIFY_PROBE for other
 GPUs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-nouveau-acpi-probe-filter-v1-1-bad7230b6774@zohomail.in>
X-B4-Tracking: v=1; b=H4sIABmTKWsC/yXMwQrCMAwA0F8ZORuwUXrwV8RDE1ONSFvadQzG/
 t2qx3d5GzStpg0u0wZVF2uW04A7TCDPkB6Kdh8GOpJ3RIR8xpT7oqFjkGJYambFaO9ZK0pkz+L
 dKQYPoyhVo62//nr7u3V+qczfE/b9Ayi4d5qAAAAA
X-Change-ID: 20261222-b4-nouveau-acpi-probe-filter-cfb6bc613fa6
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Hans de Goede <hansg@kernel.org>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Shivam Kalra <shivamkalra98@zohomail.in>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797886827; l=3069;
 i=shivamkalra98@zohomail.in; s=20260402; h=from:subject:message-id;
 bh=mycAbcsdIxl1d2YdPT5knaXih7/DE+9xeW5Lx9QilhY=;
 b=3mB79QgXe5brfQAT0f1a80u5cN4AX5Z7eM+WHEexVJgmkRmHUI1StLG8r7bl5pgGttG7lg+DL
 kO7gh0hY114BK2xBOk088Hxe3TLa849MP4Ag9UQe/813JIFBNZOq73W
X-Developer-Key: i=shivamkalra98@zohomail.in; a=ed25519;
 pk=U8kQSxcte8P8iZ6zB7phIj+Yl+i/5ntifBGuclgypx8=
X-Endpoint-Received: by B4 Relay for shivamkalra98@zohomail.in/20260402 with auth_id=716
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nouveau_display_acpi_ntfy() handles every ACPI_VIDEO_NOTIFY_PROBE (0x81)
event on the global ACPI notifier chain regardless of which ACPI video
device emitted it.

On hybrid AMD + NVIDIA laptops (observed on an HP OMEN 16), power-source
changes emit AMD ATIF's Notify(VGA_, 0x81) for the AMD iGPU. Ignoring
info->bus_id causes nouveau to spuriously wake the dGPU from D3cold and
return NOTIFY_BAD, stopping the notifier chain so amdgpu_acpi_event()
never receives the event when nouveau registers first.

When the nouveau device's ACPI companion is an ACPI video device, check
info->bus_id against acpi_device_bid(adev) and return NOTIFY_DONE on
mismatch. Keep the existing behavior when no ACPI video companion exists.

Fixes: 3a6536c51d5d ("drm/nouveau: Intercept ACPI_VIDEO_NOTIFY_PROBE")
Cc: stable@vger.kernel.org # v7.3+
Signed-off-by: Shivam Kalra <shivamkalra98@zohomail.in>
---
Tested on an HP OMEN 16 (AMD Rembrandt iGPU at VGA_, NVIDIA GA104 dGPU
at PEGP) with nouveau probing ahead of amdgpu, tracing an AC unplug via
ftrace on a TTY (display manager stopped to isolate kernel ACPI handling):

Before (nouveau wakes 0000:01:00.0 from D3cold and returns NOTIFY_BAD,
skipping amdgpu_acpi_event on the acpi_video_bus_notify kworker):
  kworker/6:2-236   [006]  405.219556: acpi_video_bus_notify
  kworker/6:2-236   [006]  405.220653: nouveau_display_acpi_ntfy
  kworker/6:2-236   [006]  405.220659: rpm_resume: 0000:01:00.0 flags-5 cnt-1 ...

After (nouveau returns NOTIFY_DONE, amdgpu_acpi_event receives the event,
and 0000:01:00.0 has zero rpm_resume events and remains suspended):
  kworker/8:1-45434 [008] 8330.037814: acpi_video_bus_notify
  kworker/8:1-45434 [008] 8330.038678: nouveau_display_acpi_ntfy
  kworker/8:1-45434 [008] 8330.038686: amdgpu_acpi_event
---
 drivers/gpu/drm/nouveau/nouveau_display.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/gpu/drm/nouveau/nouveau_display.c b/drivers/gpu/drm/nouveau/nouveau_display.c
index 07882624a7f6..ae397a73ac5d 100644
--- a/drivers/gpu/drm/nouveau/nouveau_display.c
+++ b/drivers/gpu/drm/nouveau/nouveau_display.c
@@ -36,6 +36,8 @@
 #include <drm/drm_probe_helper.h>
 #include <drm/drm_vblank.h>
 
+#include <linux/acpi.h>
+
 #include "nouveau_crtc.h"
 #include "nouveau_gem.h"
 #include "nouveau_connector.h"
@@ -517,6 +519,12 @@ nouveau_display_acpi_ntfy(struct notifier_block *nb, unsigned long val,
 
 	if (!strcmp(info->device_class, ACPI_VIDEO_CLASS)) {
 		if (info->type == ACPI_VIDEO_NOTIFY_PROBE) {
+			struct acpi_device *adev = ACPI_COMPANION(drm->dev->dev);
+
+			if (acpi_dev_is_video_device(adev) &&
+			    strcmp(info->bus_id, acpi_device_bid(adev)))
+				return NOTIFY_DONE;
+
 			ret = pm_runtime_get(drm->dev->dev);
 			if (ret == 1 || ret == -EACCES) {
 				/* If the GPU is already awake, or in a state

---
base-commit: 5fe591913550e288e3f19ef56d22f50481b397e8
change-id: 20261222-b4-nouveau-acpi-probe-filter-cfb6bc613fa6

Best regards,
--  
Shivam Kalra <shivamkalra98@zohomail.in>

