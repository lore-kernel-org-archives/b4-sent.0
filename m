From: Dominic Jackson Young <dominicy77@proton.me>
Date: Sun, 27 Dec 2026 02:36:31 +0000
Subject: [PATCH v2] drm/amdgpu/mes12: fail queue reset if shader stays busy
 after pipe reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-fix3-staging-v2-1-c1710869358a@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNzQ6CMBCEX4Xs2Rq6YBFOvofhwM9S1sSWtJVoC
 O9ui2ePX2bmmw08OSYPTbaBo5U9WxMBTxkMc2c0CR4jA+aoJGIlJn4XwodOs9GCVK3yS1n0FUq
 Ik8VRzA/dvf2xf/UPGkJypMbMPlj3Of5WmXp/1KsUUtRXmuqqKEdEui3OBmvOT4J23/cvpftJL
 roAAAA=
X-Change-ID: 20261227-fix3-staging-e6960543b721
To: amd-gfx@lists.freedesktop.org
Cc: Jesse Zhang <jesse.zhang@amd.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Felix Kuehling <Felix.Kuehling@amd.com>, Armas Spann <zappel@simple-co.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798338995; l=5998;
 i=dominicy77@proton.me; s=default; h=from:subject:message-id;
 bh=oEdmneEWID8HA3rBctdnOsYI+uqHuW4Q+G0Nlb+bGXw=;
 b=6vYn0OZ8EhiclamDEBjlNaIg9mAu6XZ5sgVIB2Zrh+okkZuedSCPnG6HIZiPjjjK7suofYUWP
 P8QEK6D+lMEDy/iY4Hviw9ciGO/QliZei7LLlEedR5zZmIQNKQCMhYW
X-Developer-Key: i=dominicy77@proton.me; a=ed25519;
 pk=TDKWI0drdgJ2w4yBLlUTwfBc3lPfM/U+S/+PV9Kwhbk=
X-Endpoint-Received: by B4 Relay for dominicy77@proton.me/default with auth_id=2004
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 913c0d83be57 ("drm/amdgpu/mes12: enable compute MMIO pipe
reset"), a compute queue whose HQD cannot be dequeued during the MMIO
queue reset ("failed to wait on hqd deactivate") falls back to a reset of
its MEC pipe, and mes_v12_0_reset_hw_queue() reports success when that
pipe reset returns 0. Before that commit the fallback returned
-EOPNOTSUPP and KFD escalated to a full GPU reset.

On a Radeon AI PRO R9700 (gfx 12.0.1) with a hung GEMM queue, the pipe
reset does not recover the device. After it, with no process left,
GRBM_STATUS stays at 0xa840782c (TA_BUSY, SPI_BUSY and CP_BUSY set), no
wave is active, and every new compute queue hangs. Because the queue
reset "succeeded", KFD marks the queue as reset and the device stays
wedged until a reboot:

  MES(0) failed to respond to msg=REMOVE_QUEUE
  MES(0) failed to respond to msg=SUSPEND
  failed to suspend all gangs
  reset compute queue (1:1:2)
  failed to wait on hqd deactivate
  queue id 0x1 at pasid 4834 is reset
  [drm] device wedged, but no recovery needed

After the pipe reset of a compute queue, wait up to usec_timeout for TA
and SPI to go idle. If they do not, return -ETIMEDOUT, so that
reset_queues_mes() fails and remove_queue_mes_on_reset_option()
escalates to a full GPU reset through kfd_hws_hang(). The check only runs
after a queue that could not be dequeued. Other work on the GPU can keep
TA or SPI busy as well; the cost is then a full reset where a queue is
already stuck.

Fixes: 913c0d83be57 ("drm/amdgpu/mes12: enable compute MMIO pipe reset")
Closes: https://github.com/ROCm/TheRock/issues/10783
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-5 umr
Signed-off-by: Dominic Jackson Young <dominicy77@proton.me>
---
Tested on one Radeon AI PRO R9700 (gfx 12.0.1, MES firmware 0x97) with
Arch Linux's 7.3.11 kernel plus this change (the same code without the
is_kq argument, which 7.3.11 does not have yet). The hang comes from a
small public reproducer: a tight loop of bf16 GEMMs on one compute queue
while a second thread copies pageable host memory to the GPU [1].

- 7.3.11 as it is: the hang leaves the card wedged until a reboot, or
  until a full reset is forced through amdgpu_gpu_recover in debugfs.
- 7.3.11 with this change: four forced hangs, each followed by "shader
  still busy after pipe reset, GRBM_STATUS 0xa840782c", "MES might be in
  unrecoverable state, issue a GPU reset", a MODE1 reset and "GPU
  reset(n) succeeded!". Afterwards GEMMs run normally and match the CPU.

The same wedge is reported with Linux 7.4.0 on RX 9070 XT cards [2]. On
amd-staging-drm-next this version is compile-tested only (W=1, no
warnings). mes_v11_0_reset_hw_queue() has the same fallback after a
failed MMIO queue reset; it is not changed here because I could not test
it. After the MODE1 reset, the PyTorch profiler on this machine records
no kernel dispatches until a reboot; I have not looked into that.

[1] https://github.com/Techlm77/gfx1201-hipblaslt-workaround/blob/main/tools/hang_ab.py
[2] https://github.com/ROCm/TheRock/issues/10783
---
Changes in v2:
- Use my full name in From: and Signed-off-by:; no code change.
- Test notes: four forced hangs instead of three.
- Link to v1: https://patch.msgid.link/20261227-fix3-staging-v1-1-98ef9734d22e@proton.me
---
 drivers/gpu/drm/amd/amdgpu/mes_v12_0.c | 45 +++++++++++++++++++++++++++++-----
 1 file changed, 39 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/amd/amdgpu/mes_v12_0.c b/drivers/gpu/drm/amd/amdgpu/mes_v12_0.c
index 988e05823..1144681d8 100644
--- a/drivers/gpu/drm/amd/amdgpu/mes_v12_0.c
+++ b/drivers/gpu/drm/amd/amdgpu/mes_v12_0.c
@@ -1200,6 +1200,30 @@ static void mes_v12_0_enable_unmapped_doorbell_handling(
 	WREG32_SOC15(GC, 0, regCP_UNMAPPED_DOORBELL, data);
 }
 
+/*
+ * When the HQD of a compute queue cannot be dequeued, the pipe reset restarts
+ * the MEC but does not clear work the queue left in the shader pipeline: a
+ * memory request of the hung queue can keep TA and SPI busy with no wave left,
+ * and every later queue hangs behind it. Wait up to usec_timeout for TA and
+ * SPI to go idle and report whether they did.
+ */
+static bool mes_v12_0_shader_idle(struct amdgpu_device *adev)
+{
+	const u32 busy = GRBM_STATUS__TA_BUSY_MASK | GRBM_STATUS__SPI_BUSY_MASK;
+	u32 status = 0;
+	int i;
+
+	for (i = 0; i < adev->usec_timeout; i++) {
+		status = RREG32_SOC15(GC, 0, regGRBM_STATUS);
+		if (!(status & busy))
+			return true;
+		udelay(1);
+	}
+	dev_err(adev->dev, "shader still busy after pipe reset, GRBM_STATUS 0x%08x\n",
+		status);
+	return false;
+}
+
 static int mes_v12_0_reset_hw_queue(struct amdgpu_mes *mes,
 				    struct mes_reset_queue_input *input)
 {
@@ -1211,12 +1235,21 @@ static int mes_v12_0_reset_hw_queue(struct amdgpu_mes *mes,
 						   input->me_id, input->pipe_id,
 						   input->queue_id, input->vmid,
 						   input->is_kq);
-		if (r)
-			return mes_v12_0_reset_pipe_mmio(mes, input->queue_type,
-							 input->me_id, input->pipe_id,
-							 input->queue_id, input->vmid,
-							 input->is_kq);
-		return 0;
+		if (!r)
+			return 0;
+		r = mes_v12_0_reset_pipe_mmio(mes, input->queue_type,
+					      input->me_id, input->pipe_id,
+					      input->queue_id, input->vmid,
+					      input->is_kq);
+		/*
+		 * The queue could not be dequeued. If the shader pipeline does
+		 * not drain after the pipe reset, the reset did not recover the
+		 * queue: fail, so that the caller escalates to a full GPU reset.
+		 */
+		if (!r && input->queue_type == AMDGPU_RING_TYPE_COMPUTE &&
+		    !mes_v12_0_shader_idle(mes->adev))
+			r = -ETIMEDOUT;
+		return r;
 	}
 
 	memset(&mes_reset_queue_pkt, 0, sizeof(mes_reset_queue_pkt));

---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261227-fix3-staging-e6960543b721

Best regards,
--  
Dominic Jackson Young <dominicy77@proton.me>

