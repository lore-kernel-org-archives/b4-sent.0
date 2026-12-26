From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:11:41 +0800
Subject: [PATCH] drm/msm/mdp4: Enable MDP4 clocks in mdp4_irq_postinstall()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-12-mdp4-irq-postinstall-v1-1-934daf634b34@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFwDMGsC/yXMwQrCMAwA0F8ZORswtUz0V8RD22Ua6bradCKM/
 btVj+/yVlAuwgrnboXCL1GZUwPtOgh3l26MMjSD2ZuejDliXCZxSAanIVuU8sQ8a5Wk1cWIgZn
 8yZO1dIB25MKjvH//5fq3Lv7BoX5T2LYPxdg50oEAAAA=
X-Change-ID: 20261227-lumia-12-mdp4-irq-postinstall-cee1b9b14413
To: Dmitry Baryshkov <lumag@kernel.org>, 
 Rob Clark <robin.clark@oss.qualcomm.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: freedreno@lists.freedesktop.org, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 linux-arm-msm@vger.kernel.org, Sean Paul <sean@poorly.run>, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308702; l=1799;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=AkbOq/gqAbRPBVtxalZ8G1yjfY/FSgVW65aqPIFMWyE=;
 b=ViVsXfPQAVe5sKrBl2VeSrrWh3PR4r5dhhUdqFZqJ41tpeq60YQgm1I0XejM5JaufE9Efl006
 vHcC+IwLaYyAQOteAcs7z5aU9O4JG9FYWPA+2VD6I+4PhQYCoSKZIeg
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

Fixes: aa80a4a5190e ("drm/msm: kexec fixes")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with auditing MDP4
clocked register accesses during IRQ installation and drafting this
patch; verified on real MSM8960 MDP4 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).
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

