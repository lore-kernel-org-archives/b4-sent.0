From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 14:01:59 +0800
Subject: [PATCH v3] drm/msm: Reset per-ring cur_ctx_seqno on
 msm_gpu_hw_init()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-10-msm-gpu-ctx-seqno-v3-1-7a41e9d4ad6e@gmail.com>
X-B4-Tracking: v=1; b=H4sIANapMGsC/43NQQ6CMBCF4auQrh3TlgjiynsYF6WdwhhKkQLBE
 O5uwY1Lln/y8r2FBewJA7slC+txokC+jZGeEqZr1VYIZGIzyWUmpMyhGR0pEBxccFB1I+hhhoD
 v1kOaW65FKpVRyCLQ9Whp3vHH89dhLF+oh03cFjWFwfef/X0S2+7Q0SRAQJZxnRl+NUWJ98opa
 s7aO7YdTfI4JSNV2PzCTWmk1fqfWtf1C5sdQAghAQAA
X-Change-ID: 20261227-lumia-10-msm-gpu-ctx-seqno-37f0c132adae
To: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Rob Clark <robin.clark@oss.qualcomm.com>
Cc: Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, freedreno@lists.freedesktop.org, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, dri-devel@lists.freedesktop.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798351320; l=2575;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=jyhoC5/SYW00zlvpUXRIBoeDu5cVo5EUNOdA1w0vDp8=;
 b=Ff0zTY4Dn0KFbAVnoWy6YswjOD9SSwK4hL2vtDLKlXZJC4rw6EAOBEIA8n+BrLzDoRL/5Lwfb
 R2yltkMR9paCLIYgvRuqSj48Gtj/seVbRqjuDUhuCi7ksV3vdoJ5bNL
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

Fixes: eeb754746b14 ("drm/msm/gpu: use pm-runtime")
Fixes: bd6f82d82894 ("drm/msm: add basic hangcheck/recovery mechanism")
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
Changes in v3:
- Declare the loop counter inside the for statement (Rob Clark).
- Resend with full dri-devel, freedreno, and linux-arm-msm CC list
  (accidentally dropped due to terminal line wrap in v2).
- Link to v2: https://patch.msgid.link/20261227-lumia-10-msm-gpu-ctx-seqno-v2-1-9f750dbd2fcc@gmail.com

Changes in v2:
- Update Fixes tags to point to the commits that introduced runtime PM
  re-initialization and GPU recovery instead of later context-tracking
  refactorings.
- Link to v1: https://patch.msgid.link/20261227-lumia-10-msm-gpu-ctx-seqno-v1-1-660c6d08d9be@gmail.com
---
 drivers/gpu/drm/msm/msm_gpu.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/gpu/drm/msm/msm_gpu.c b/drivers/gpu/drm/msm/msm_gpu.c
index 1fa22d3d1..e5e01e016 100644
--- a/drivers/gpu/drm/msm/msm_gpu.c
+++ b/drivers/gpu/drm/msm/msm_gpu.c
@@ -169,6 +169,8 @@ int msm_gpu_hw_init(struct msm_gpu *gpu)
 	disable_irq(gpu->irq);
 	ret = gpu->funcs->hw_init(gpu);
 	if (!ret) {
+		for (int i = 0; i < gpu->nr_rings; i++)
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

