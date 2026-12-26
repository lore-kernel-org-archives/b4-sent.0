From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:10:51 +0800
Subject: [PATCH] drm/msm: Reset per-ring cur_ctx_seqno on msm_gpu_hw_init()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-10-msm-gpu-ctx-seqno-v1-1-660c6d08d9be@gmail.com>
X-B4-Tracking: v=1; b=H4sIACoDMGsC/yXMwQqDMAwA0F+RnA20ESbsV8YOtUaNrNU1VgTx3
 9dtx3d5JygnYYV7dULiXVSWWGDrCvzk4sgofTGQoZslavGVgzi0BoMGHNeMfjtQ+R0XbNrBeNu
 Q6x1DCdbEgxy//PH8W3M3s9++I1zXB00RGyt+AAAA
X-Change-ID: 20261227-lumia-10-msm-gpu-ctx-seqno-37f0c132adae
To: Dmitry Baryshkov <lumag@kernel.org>, Simona Vetter <simona@ffwll.ch>, 
 David Airlie <airlied@gmail.com>, Rob Clark <robin.clark@oss.qualcomm.com>
Cc: dri-devel@lists.freedesktop.org, Konrad Dybcio <konradybcio@kernel.org>, 
 Marijn Suijten <marijn.suijten@somainline.org>, Sean Paul <sean@poorly.run>, 
 linux-arm-msm@vger.kernel.org, Jessica Zhang <jesszhan0024@gmail.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, linux-kernel@vger.kernel.org, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, freedreno@lists.freedesktop.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308652; l=1986;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=MATWRX5fON4mbcN2TEr2d5knATh2g5aNIh+BSJXvZMI=;
 b=DitOwps+DteidGzaiHAvUqWiQ+0vBzcKbVsJdPTOyU5iLxthExnIoXWprOYG7OlAvsTJaEeFP
 qtoSglIZ8W/DndRJ56XkmpCWLxuy7xqEvJvoTTOH+NGICZ9ojQzMW9K
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

a2xx, a3xx, a4xx, and a5xx submit paths skip
MSM_SUBMIT_CMD_CTX_RESTORE_BUF when ring->cur_ctx_seqno matches
submit->queue->ctx->seqno. While a6xx_gpu resets
gpu->rb[i]->cur_ctx_seqno = 0 inside its hw_init(), a2xx through a5xx
do not. After runtime suspend/resume or GPU recovery triggers
msm_gpu_hw_init(), hardware state is reset, yet the first submit from
the previously active context skips its context restore buffer.

Reset cur_ctx_seqno to 0 for all rings in msm_gpu_hw_init() once
gpu->funcs->hw_init() succeeds so every Adreno generation restores
context state on the next submit.

Tested on Nokia Lumia 1020 (MSM8960v3 / Adreno 225) with runtime
autosuspend enabled.

Fixes: 1d054c9b8457 ("drm/msm: Drop priv->lastctx")
Fixes: 3241504ea261 ("drm/msm/a6xx: Track current_ctx_seqno per ring")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with auditing
MSM_SUBMIT_CMD_CTX_RESTORE_BUF skipping across runtime suspend/resume
on Adreno 225 and drafting this patch; verified on real MSM8960 /
Adreno 225 hardware (Nokia Lumia 1020 RM-875) running Linux 6.12 and
rebased onto linux-next (next-20261221).
---
 drivers/gpu/drm/msm/msm_gpu.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/gpu/drm/msm/msm_gpu.c b/drivers/gpu/drm/msm/msm_gpu.c
index 1fa22d3d1..7a0690201 100644
--- a/drivers/gpu/drm/msm/msm_gpu.c
+++ b/drivers/gpu/drm/msm/msm_gpu.c
@@ -169,6 +169,10 @@ int msm_gpu_hw_init(struct msm_gpu *gpu)
 	disable_irq(gpu->irq);
 	ret = gpu->funcs->hw_init(gpu);
 	if (!ret) {
+		int i;
+
+		for (i = 0; i < gpu->nr_rings; i++)
+			gpu->rb[i]->cur_ctx_seqno = 0;
 		msm_perfcntr_resume(gpu);
 		gpu->needs_hw_init = false;
 	}

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-10-msm-gpu-ctx-seqno-37f0c132adae

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

