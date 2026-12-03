From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 02 Dec 2026 20:24:11 -0600
Subject: [PATCH] thermal: int340x: processor_thermal: Fix trip restore on
 resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-kbug-l2325-v1-1-94711d5ff6f6@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAMrSEGsC/yXMQQ5AMBCF4avIrDXRShVXEQutwSBIi0gad1dsX
 vIt3u/BoSV0UEYeLJ7kaF0CeByBGZqlR0ZtMIhEZDwMm/TRs1mkQjJslcqLXPJGcgiHzWJH1xe
 r6t/u0COa/S3AfT/YHmHibgAAAA==
X-Change-ID: 20261202-kbug-l2325-ed7789851a51
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>
Cc: Zhang Rui <rui.zhang@intel.com>, Lukasz Luba <lukasz.luba@arm.com>, 
 Srinivas Pandruvada <srinivas.pandruvada@linux.intel.com>, 
 linux-pm@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796264650; l=2353;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=TMabaqGommTCzDeboEUjFk/voPUK0DBgqAzj5MA77PE=;
 b=wMvCgxnK0kyHon+hobypI/ieeaks/FAG7EnupeLDRZI8q0xXGAIX00CfyWgG0cbIDrYqPTd6M
 VkfyfxxpDGZCaULWVPXIOyJCZYbeBG90euPLauT3JkE2EP15g7uUQE4
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sys_set_trip_temp() programs PROC_THERMAL_MMIO_THRES_0 with the trip
relative to TJ-max (tjmax - temp / 1000) and saves the absolute
temperature in millidegrees in stored_thres. get_trip_temp() decodes
the register the same way.

proc_thermal_pci_resume() however writes stored_thres / 1000, the
absolute temperature in degrees, to THRES_0. With TJ-max of 100 C and
a 90 C trip, 10 is programmed when the trip is set but 90 after resume,
so the hardware thermal interrupt fires at a very different temperature
than the configured trip until the trip is written again.

Read TJ-max in the resume path and write tjmax - stored_thres / 1000,
as sys_set_trip_temp() does.

Found by a static analysis tool.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: acd65d5d1cf4 ("thermal/drivers/int340x/processor_thermal: Add PCI MMIO based thermal driver")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/thermal/intel/int340x_thermal/processor_thermal_device_pci.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/thermal/intel/int340x_thermal/processor_thermal_device_pci.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/thermal/intel/int340x_thermal/processor_thermal_device_pci.c b/drivers/thermal/intel/int340x_thermal/processor_thermal_device_pci.c
index f218ee247ab4..6d884fb39455 100644
--- a/drivers/thermal/intel/int340x_thermal/processor_thermal_device_pci.c
+++ b/drivers/thermal/intel/int340x_thermal/processor_thermal_device_pci.c
@@ -459,8 +459,11 @@ static int proc_thermal_pci_resume(struct device *dev)
 	pci_info = proc_priv->priv_data;
 
 	if (pci_info->stored_thres) {
+		int tjmax;
+
+		proc_thermal_mmio_read(pci_info, PROC_THERMAL_MMIO_TJMAX, &tjmax);
 		proc_thermal_mmio_write(pci_info, PROC_THERMAL_MMIO_THRES_0,
-					 pci_info->stored_thres / 1000);
+					tjmax - pci_info->stored_thres / 1000);
 		proc_thermal_mmio_write(pci_info, PROC_THERMAL_MMIO_INT_ENABLE_0, 1);
 	}
 

---
base-commit: 52424a7805a05286743a5e9cb2dfe6548480b4af
change-id: 20261202-kbug-l2325-ed7789851a51

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

