From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:08:02 +0300
Subject: [PATCH v2 07/10] media: qcom: camss: Make VBIF settings
 SoC-specific
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-7-840b98d8183a@mainlining.org>
References: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
In-Reply-To: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 phone-devel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Muzaffer Kadir <muzafferkadir@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=3350;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=kJfrR7WS0oN9OJSqXvJoZKt+q3ZtURxQUOHzp97ECjs=;
 b=76uKs9Zb6ynOzHLG2N7EmGCVoGWCXcDd8HFIJ5RQZ7goEz3lOsF+1uZFOW/3xZjb2HdSP5uCD
 531+v3iKbCpC3Qrzsv0yTQAl6L25eqmuNGf0HcbWMMnS4pLRSev9j8p
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

VBIF settings differ between MSM8939 and MSM8952.

Move the VBIF register settings into the SoC-specific VFE
resources so that each SoC can provide its own configuration.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/media/platform/qcom/camss/camss-vfe-vbif.c | 12 +++++++-----
 drivers/media/platform/qcom/camss/camss-vfe.h      | 11 +++++++++++
 drivers/media/platform/qcom/camss/camss.c          |  5 +++++
 3 files changed, 23 insertions(+), 5 deletions(-)

diff --git a/drivers/media/platform/qcom/camss/camss-vfe-vbif.c b/drivers/media/platform/qcom/camss/camss-vfe-vbif.c
index 911f8da02f1f..5a2db9a2a14b 100644
--- a/drivers/media/platform/qcom/camss/camss-vfe-vbif.c
+++ b/drivers/media/platform/qcom/camss/camss-vfe-vbif.c
@@ -14,9 +14,6 @@
 #include "camss-vfe.h"
 #include "camss-vfe-vbif.h"
 
-#define VBIF_FIXED_SORT_EN	0x30
-#define VBIF_FIXED_SORT_SEL0	0x34
-
 void vfe_vbif_write_reg(struct vfe_device *vfe, u32 reg, u32 val)
 {
 	writel_relaxed(val, vfe->vbif_base + reg);
@@ -24,8 +21,13 @@ void vfe_vbif_write_reg(struct vfe_device *vfe, u32 reg, u32 val)
 
 int vfe_vbif_apply_settings(struct vfe_device *vfe)
 {
-	vfe_vbif_write_reg(vfe, VBIF_FIXED_SORT_EN, 0xfff);
-	vfe_vbif_write_reg(vfe, VBIF_FIXED_SORT_SEL0, 0x555000);
+	unsigned int i;
+
+	for (i = 0; i < vfe->res->num_vbif_settings; ++i) {
+		const struct vbif_setting setting = vfe->res->vbif_settings[i];
+
+		vfe_vbif_write_reg(vfe, setting.reg, setting.val);
+	}
 
 	return 0;
 }
diff --git a/drivers/media/platform/qcom/camss/camss-vfe.h b/drivers/media/platform/qcom/camss/camss-vfe.h
index 473226fe9942..86c145200faa 100644
--- a/drivers/media/platform/qcom/camss/camss-vfe.h
+++ b/drivers/media/platform/qcom/camss/camss-vfe.h
@@ -31,6 +31,10 @@
 /* Frame drop value. VAL + UPDATES - 1 should not exceed 31 */
 #define VFE_FRAME_DROP_VAL 30
 
+#define VBIF_FIXED_SORT_EN		0x30
+#define VBIF_FIXED_SORT_SEL0		0x34
+#define VBIF_ROUND_ROBIN_QOS_ARB	0x124
+
 #define vfe_line_array(ptr_line)	\
 	((const struct vfe_line (*)[]) &(ptr_line)[-(ptr_line)->id])
 
@@ -135,6 +139,11 @@ struct vfe_isr_ops {
 	void (*wm_done)(struct vfe_device *vfe, u8 wm);
 };
 
+struct vbif_setting {
+	u32 reg;
+	u32 val;
+};
+
 struct vfe_subdev_resources {
 	bool is_lite;
 	u8 line_num;
@@ -143,6 +152,8 @@ struct vfe_subdev_resources {
 	bool has_vbif;
 	char *vbif_name;
 	bool has_ds;
+	int num_vbif_settings;
+	const struct vbif_setting *vbif_settings;
 	const struct vfe_hw_ops *hw_ops;
 	const struct camss_formats *formats_rdi;
 	const struct camss_formats *formats_pix;
diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index 72355d94d952..ea746dfca506 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -524,6 +524,11 @@ static const struct camss_subdev_resources vfe_res_8x39[] = {
 			.line_num = 3,
 			.has_vbif = true,
 			.vbif_name = "vfe0_vbif",
+			.num_vbif_settings = 2,
+			.vbif_settings = (const struct vbif_setting[]) {
+				{ VBIF_FIXED_SORT_EN, 0xfff },
+				{ VBIF_FIXED_SORT_SEL0, 0x555000 },
+			},
 			.hw_ops = &vfe_ops_4_1,
 			.formats_rdi = &vfe_formats_rdi_8x16,
 			.formats_pix = &vfe_formats_pix_8x16

-- 
2.56.1

