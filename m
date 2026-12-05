From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Sat, 05 Dec 2026 10:55:11 +0100
Subject: [PATCH] drm/msm/dp: write the Qualcomm source OUI before eDP link
 bring-up
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-dp_send_qcom_oui-v1-1-b0b2332dd226@oldschoolsolutions.biz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBPUSrCrRIjkWLNISymC8O5Jy
 7f4/4WMiTDD2LyQ8KZMMVSItoFls2FFRq4aJJdKSD4wd5iMwZlzibuJFzEttNJ9h9bbDmp2JPT
 0/MtpLuUD9sJ0YGIAAAA=
X-Change-ID: 20261205-dp_send_qcom_oui-9196943eafa3
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796464515; l=3411;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=ldgAOAJU18c33NXUX7G2+gAESDu8iAT0ykapQdZml80=;
 b=DshDMpRG792Tg0oj13iNZEED4bN7sGMwCSyGnhOF3D9HE3Di/S1JBjHJFJN8+hxcJR2b6R2HO
 aVyrq0J8nwWAf6LbmeukC3Buz+CJgaYR/79KouLXzdbjkrNpjEls9GJ
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some eDP panels, e.g. the Samsung ATNA40CT01 OLED on the Lenovo IdeaPad
Slim 5x, only accept DPCD backlight writes once the source has identified
itself through DP_SOURCE_OUI. The UEFI GOP writes the Qualcomm OUI
(8c:fd:f0) on a cold boot, but the panel forgets it when its supply rail
is switched off, e.g. across s2idle. The panel then ignores the backlight
brightness writes and stays stuck at maximum brightness after resume.

Write the OUI for eDP sinks from msm_dp_display_prepare_link(), right
after the PHY is up and AUX is usable and before link training, which is
also where the panel has already been prepared by the panel bridge's
pre_enable and the backlight is not enabled yet. Like i915 does for the
Intel OUI, read DP_SOURCE_OUI first and only write it if the read failed
or the value differs, to avoid clearing any sink state by accident.

Use drm_dp_dpcd_write_data() to check the transfer size as well as the
return code.

Root cause found by Stewings, who diffed the panel's DPCD between a cold
boot and a resume from s2idle [1].

[1]: https://github.com/jglathe/linux_ms_dev_kit/issues/102

Assisted-by: Grok Bot
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/gpu/drm/msm/dp/dp_display.c | 29 +++++++++++++++++++++++++++++
 1 file changed, 29 insertions(+)

diff --git a/drivers/gpu/drm/msm/dp/dp_display.c b/drivers/gpu/drm/msm/dp/dp_display.c
index 29032fb61443e..d4bf60e7cec2e 100644
--- a/drivers/gpu/drm/msm/dp/dp_display.c
+++ b/drivers/gpu/drm/msm/dp/dp_display.c
@@ -628,6 +628,32 @@ static int msm_dp_display_set_mode(struct msm_dp *msm_dp_display,
 	return 0;
 }
 
+/**
+ * msm_dp_display_write_source_oui() - tell an eDP sink who the source is
+ * @dp: main display data structure
+ *
+ * Some eDP panels only honour their vendor specific DPCD backlight controls
+ * once the source has identified itself via DP_SOURCE_OUI, and forget the OUI
+ * whenever the panel is power cycled. Write it before the link is brought up,
+ * like i915 does, but leave it alone if the sink already has the value we
+ * want, so that no sink state is cleared by accident.
+ */
+static void msm_dp_display_write_source_oui(struct msm_dp_display_private *dp)
+{
+	/* Not const: drm_dp_dpcd_write_data() takes a non-const buffer */
+	u8 qcom_oui[] = { 0x8c, 0xfd, 0xf0 };
+	u8 buf[sizeof(qcom_oui)] = {};
+
+	if (drm_dp_dpcd_read_data(dp->aux, DP_SOURCE_OUI, buf, sizeof(buf)) < 0)
+		drm_dbg_dp(dp->drm_dev, "failed to read the source OUI\n");
+
+	if (!memcmp(buf, qcom_oui, sizeof(qcom_oui)))
+		return;
+
+	if (drm_dp_dpcd_write_data(dp->aux, DP_SOURCE_OUI, qcom_oui, sizeof(qcom_oui)) < 0)
+		drm_dbg_dp(dp->drm_dev, "failed to write the source OUI\n");
+}
+
 static int msm_dp_display_prepare_link(struct msm_dp_display_private *dp)
 {
 	struct msm_dp *msm_dp_display = &dp->msm_dp_display;
@@ -653,6 +679,9 @@ static int msm_dp_display_prepare_link(struct msm_dp_display_private *dp)
 		force_link_train = true;
 	}
 
+	if (msm_dp_display->is_edp)
+		msm_dp_display_write_source_oui(dp);
+
 	rc = msm_dp_ctrl_on_link(dp->ctrl, dp->panel);
 	if (rc) {
 		DRM_ERROR("Failed link training (rc=%d)\n", rc);

---
base-commit: dca2f1b25860f8caa0406f858e76a3a21671a012
change-id: 20261205-dp_send_qcom_oui-9196943eafa3

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

