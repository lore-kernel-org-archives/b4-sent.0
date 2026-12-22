From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:08:01 +0300
Subject: [PATCH v2 06/10] media: qcom: camss: vfe-4.1: Add Danger/Safe
 write
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-6-840b98d8183a@mainlining.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=3716;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=a8386kqyH0VBy24JUY+aPojircqftzOiwWHk4GDSYxg=;
 b=Ve2czT0WwhtHfzy8Z+ElUnMUNDEHJpQKeF5EsrX1khVui/aOcUVAvyooYRy8AL3RSHefChrlE
 cJYxYHKvAMADqhwujOaTO3pM8DYPFYpo4HjRfoTfhb0ODutcK3eHrgL
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The vendor kernel performs the Danger/Safe write sequence
on the MSM8952 VFE.

Replicate this sequence in the upstream driver to ensure the
required register writes are performed during VFE initialization.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/media/platform/qcom/camss/camss-vfe-4-1.c | 43 ++++++++++++++++++++++-
 drivers/media/platform/qcom/camss/camss-vfe.h     |  1 +
 2 files changed, 43 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/camss/camss-vfe-4-1.c b/drivers/media/platform/qcom/camss/camss-vfe-4-1.c
index 53ebc12c4526..bdfebaa4c84a 100644
--- a/drivers/media/platform/qcom/camss/camss-vfe-4-1.c
+++ b/drivers/media/platform/qcom/camss/camss-vfe-4-1.c
@@ -130,6 +130,26 @@
 #define VFE_0_BUS_BDG_QOS_CFG_7		0x2e0
 #define VFE_0_BUS_BDG_QOS_CFG_7_CFG	0x0001aaa5
 
+#define VFE_0_BUS_BDG_DS_CFG_0		0x988
+#define VFE_0_BUS_BDG_DS_CFG_0_CFG	0xcccc1111
+#define VFE_0_BUS_BDG_DS_CFG_1		0x98c
+#define VFE_0_BUS_BDG_DS_CFG_2		0x990
+#define VFE_0_BUS_BDG_DS_CFG_3		0x994
+#define VFE_0_BUS_BDG_DS_CFG_4		0x998
+#define VFE_0_BUS_BDG_DS_CFG_5		0x99c
+#define VFE_0_BUS_BDG_DS_CFG_6		0x9a0
+#define VFE_0_BUS_BDG_DS_CFG_7		0x9a4
+#define VFE_0_BUS_BDG_DS_CFG_8		0x9a8
+#define VFE_0_BUS_BDG_DS_CFG_9		0x9ac
+#define VFE_0_BUS_BDG_DS_CFG_10		0x9b0
+#define VFE_0_BUS_BDG_DS_CFG_11		0x9b4
+#define VFE_0_BUS_BDG_DS_CFG_12		0x9b8
+#define VFE_0_BUS_BDG_DS_CFG_13		0x9bc
+#define VFE_0_BUS_BDG_DS_CFG_14		0x9c0
+#define VFE_0_BUS_BDG_DS_CFG_15		0x9c4
+#define VFE_0_BUS_BDG_DS_CFG_16		0x9c8
+#define VFE_0_BUS_BDG_DS_CFG_16_CFG	0x00000103
+
 #define VFE_0_RDI_CFG_x(x)		(0x2e8 + (0x4 * (x)))
 #define VFE_0_RDI_CFG_x_RDI_STREAM_SEL_SHIFT	28
 #define VFE_0_RDI_CFG_x_RDI_STREAM_SEL_MASK	(0xf << 28)
@@ -784,7 +804,28 @@ static void vfe_set_qos(struct vfe_device *vfe)
 
 static void vfe_set_ds(struct vfe_device *vfe)
 {
-	/* empty */
+	if (vfe->res->has_ds) {
+		u32 val = VFE_0_BUS_BDG_DS_CFG_0_CFG;
+		u32 val16 = VFE_0_BUS_BDG_DS_CFG_16_CFG;
+
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_0);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_1);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_2);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_3);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_4);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_5);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_6);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_7);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_8);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_9);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_10);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_11);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_12);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_13);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_14);
+		writel_relaxed(val, vfe->base + VFE_0_BUS_BDG_DS_CFG_15);
+		writel_relaxed(val16, vfe->base + VFE_0_BUS_BDG_DS_CFG_16);
+	}
 }
 
 static void vfe_set_cgc_override(struct vfe_device *vfe, u8 wm, u8 enable)
diff --git a/drivers/media/platform/qcom/camss/camss-vfe.h b/drivers/media/platform/qcom/camss/camss-vfe.h
index c37526caf9a6..473226fe9942 100644
--- a/drivers/media/platform/qcom/camss/camss-vfe.h
+++ b/drivers/media/platform/qcom/camss/camss-vfe.h
@@ -142,6 +142,7 @@ struct vfe_subdev_resources {
 	char *pd_name;
 	bool has_vbif;
 	char *vbif_name;
+	bool has_ds;
 	const struct vfe_hw_ops *hw_ops;
 	const struct camss_formats *formats_rdi;
 	const struct camss_formats *formats_pix;

-- 
2.56.1

