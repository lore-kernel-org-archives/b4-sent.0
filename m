From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:37:12 +0800
Subject: [PATCH v2] drm/msm/mdp4: Enable MDP4 clocks in
 mdp4_irq_postinstall()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-12-mdp4-irq-postinstall-v2-1-b946caa52b64@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFcJMGsC/42OSw6CMBRFt0I69hn7CQZH7sMwaMsDnmkptoVoC
 HsXcAMOT3Jy7l1YwkiY2K1YWMSZEoVhA3EqmO310CFQszETF1FyIa7gJk8auADfjAoovmAMKdO
 QsnYOLCI3leFKccm2xhixpffRf9Q/TpN5os17dDd6SjnEz3Fg5rv379bMgUMlVaPbUioj1b3zm
 tzZBs/qdV2//R6AltwAAAA=
X-Change-ID: 20261227-lumia-12-mdp4-irq-postinstall-cee1b9b14413
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: Abhinav Kumar <abhinav.kumar@linux.dev>, Sean Paul <sean@poorly.run>, 
 dri-devel@lists.freedesktop.org, Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798310233; l=2100;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=c5tudxbyny36zCZfPc/vzNfqf3uthw+CgoC8wSAddd8=;
 b=3p372IQvX87f2IPvpzh+GhKirJ4KCVcnYqEzSk3hrYWiYlRqb+BYa1xCyjNoP9GkplsoNg2I4
 eU8LGF/673sCNOnJgwXDt2UJwX4e0Zs4/i8aJGGGiezw3d5OE5IzNwn
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mdp4_irq_preinstall() and mdp4_irq_uninstall() bracket their MDP4
interrupt register writes with mdp4_enable() and mdp4_disable(), and
mdp5_irq_postinstall() similarly wraps mdp_irq_register() with runtime
PM. However, mdp4_irq_postinstall() calls mdp_irq_register() without
enabling MDP4 clocks, causing mdp4_set_irqmask() to write
REG_MDP4_INTR_CLEAR and REG_MDP4_INTR_ENABLE while MDP4 clocks are off
during msm_irq_install().

Bracket mdp_irq_register() with mdp4_enable() and mdp4_disable() in
mdp4_irq_postinstall().

Tested on Nokia Lumia 1020 (MSM8960 MDP4).

Fixes: c8afe684c95c ("drm/msm: basic KMS driver for snapdragon")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with auditing MDP4
clocked register accesses during IRQ installation and drafting this
patch; verified on real MSM8960 MDP4 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).
---
Changes in v2:
- Point Fixes tag to c8afe684c95c ("drm/msm: basic KMS driver for
  snapdragon") instead of aa80a4a5190e ("drm/msm: kexec fixes").
- No code changes.
- Link to v1: https://patch.msgid.link/20261227-lumia-12-mdp4-irq-postinstall-v1-1-934daf634b34@gmail.com
---
 drivers/gpu/drm/msm/disp/mdp4/mdp4_irq.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/gpu/drm/msm/disp/mdp4/mdp4_irq.c b/drivers/gpu/drm/msm/disp/mdp4/mdp4_irq.c
index ddcdd5e87..35dcc31d2 100644
--- a/drivers/gpu/drm/msm/disp/mdp4/mdp4_irq.c
+++ b/drivers/gpu/drm/msm/disp/mdp4/mdp4_irq.c
@@ -51,7 +51,9 @@ int mdp4_irq_postinstall(struct msm_kms *kms)
 	error_handler->irqmask = MDP4_IRQ_PRIMARY_INTF_UDERRUN |
 			MDP4_IRQ_EXTERNAL_INTF_UDERRUN;
 
+	mdp4_enable(mdp4_kms);
 	mdp_irq_register(mdp_kms, error_handler);
+	mdp4_disable(mdp4_kms);
 
 	return 0;
 }

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-12-mdp4-irq-postinstall-cee1b9b14413

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

