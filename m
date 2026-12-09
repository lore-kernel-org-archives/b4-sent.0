From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 17:25:05 +0000
Subject: [PATCH RFC] accel/ivpu: Require CAP_PERFMON to start the metric
 streamer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-ivpu-ms-rfc-v1-1-090dc16b4d01@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPCOGWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3cyyglLd3GLdorRk3cREyxTLlNRkC9MkAyWgjoKi1LTMCrBp0Up
 Bbs5KsRDB4tKkrNTkEpA5SrW1AKUvmk50AAAA
X-Change-ID: 20261209-ivpu-ms-rfc-aa9d9dec85b0
To: ogabbay@kernel.org, andrzej.kacprowski@linux.intel.com, 
 dawid.osuchowski@linux.intel.com, karol.wachowski@linux.intel.com
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 jacek.lawrynowicz@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796837105; l=3131;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=bpTbAIfoUtBMmbdLBbYRnXUf/du+kx22MeNtAmszzl0=;
 b=F107liA/9ST64ZTHA3r5Sm1+px7K4R9Yn+T5UkuYjEZrrs9f4TxYooRnZY2sIWNkvbqcbD20q
 ycCPo1rzMirCa+SI0Jrl17ZJkT/fMhtqYteQgME3HjG/dz6lluS7KL/
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

The metric streamer ioctls need no privilege, so any user who can open
the accel node can sample NPU metrics. The request that
ivpu_jsm_metric_streamer_start() sends to the firmware only carries the
metric group mask, the sampling rate and the buffer:

	req.payload.metric_streamer_start.metric_group_mask = metric_group_mask;
	req.payload.metric_streamer_start.sampling_rate = sampling_rate;
	req.payload.metric_streamer_start.buffer_addr = buffer_addr;
	req.payload.metric_streamer_start.buffer_size = buffer_size;

There is no context ID, so the driver does not ask the firmware to
limit the counters to the caller's work. Intel's VTune documentation
for NPU profiling also says that it "collects metrics system-wide,
similar to CPU uncore metrics" [1]. If that holds for these metric
groups, the counters, such as DMA bandwidth and cache hits and misses,
include the work of other users.

i915 restricts global OA sampling with perfmon_capable() when
perf_stream_paranoid is enabled. Propose the same capability
requirement for starting an IVPU metric streamer: return -EACCES unless
the caller has CAP_PERFMON or CAP_SYS_ADMIN.

Found with a static analysis tool and checked by hand.

Link: https://www.intel.com/content/www/us/en/docs/vtune-profiler/user-guide/2026-0/npu-exploration-analysis.html [1]
Fixes: cdfad4db7756 ("accel/ivpu: Add NPU profiling support")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
This is an RFC because I can't see in the driver what the firmware
actually samples, and because it changes what users in the render or
video group can do. Two questions:

- Intel's NPU profiling documentation describes metric collection as
  system-wide. Does that scope apply to the metric groups exposed
  through this ioctl on all supported devices and firmware versions?
  If they only count the caller's own work, this patch is not needed.
- If they are system-wide, should IVPU use a direct perfmon_capable()
  check as here, follow the system-wide perf permission policy (as xe
  does with perf_allow_cpu()), or provide an administrator-controlled
  opt-out like i915's perf_stream_paranoid, so that unprivileged
  profiling keeps working where the admin allows it?

Found by code inspection; compile tested only (W=1), not tested on
hardware.
---
 drivers/accel/ivpu/ivpu_ms.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/accel/ivpu/ivpu_ms.c b/drivers/accel/ivpu/ivpu_ms.c
index 489ab51d3341..2d19b089792a 100644
--- a/drivers/accel/ivpu/ivpu_ms.c
+++ b/drivers/accel/ivpu/ivpu_ms.c
@@ -4,6 +4,7 @@
  */
 
 #include <drm/drm_file.h>
+#include <linux/capability.h>
 #include <linux/pm_runtime.h>
 
 #include "ivpu_drv.h"
@@ -46,6 +47,9 @@ int ivpu_ms_start_ioctl(struct drm_device *dev, void *data, struct drm_file *fil
 	    args->sampling_period_ns < MS_MIN_SAMPLE_PERIOD_NS)
 		return -EINVAL;
 
+	if (!perfmon_capable())
+		return -EACCES;
+
 	ret = ivpu_rpm_get(vdev);
 	if (ret < 0)
 		return ret;



