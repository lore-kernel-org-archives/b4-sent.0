From: Devon Openheim <devopenm@proton.me>
Date: Thu, 24 Dec 2026 08:50:19 +0100
Subject: [PATCH v3 2/6] media: venus: pm_helpers: guard v3 vcodec power
 control when clocks are absent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-msm8937-venus-v3-2-9e01cb0176b4@proton.me>
References: <20261224-b4-msm8937-venus-v3-0-9e01cb0176b4@proton.me>
In-Reply-To: <20261224-b4-msm8937-venus-v3-0-9e01cb0176b4@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798098618; l=1411;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=TZNru8KATeEmZtgVzJs6OZ++TQUftkfnF9q9gk6Qsfk=;
 b=JiBwLDaPvIdmp3g3w1dtygG8WyoEjkaasHI/0y9CS3tyF6GOq6nd9Z8fFvGID7tgF9Wkw+a9A
 gsTb/UvTrArDNCJdxlgGJanau/HcS0MraID2qdJaaEmVxf+fHfPpPzb
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Guard vdec_power_v3() and venc_power_v3() to return 0 without pulsing
WRAPPER_VDEC_VCODEC_POWER_CONTROL or WRAPPER_VENC_VCODEC_POWER_CONTROL
when vcodec_clks_num is 0 or vcodec0_clks[0] / vcodec1_clks[0] is NULL.
This prepares for single-core HFI v3 SoCs (such as MSM8937) that
declare their core clock in vcodec_clks rather than vcodec0_clks or
vcodec1_clks.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/media/platform/qcom/venus/pm_helpers.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/media/platform/qcom/venus/pm_helpers.c b/drivers/media/platform/qcom/venus/pm_helpers.c
index e88e66be4..6031c3670 100644
--- a/drivers/media/platform/qcom/venus/pm_helpers.c
+++ b/drivers/media/platform/qcom/venus/pm_helpers.c
@@ -500,6 +500,9 @@ static int vdec_power_v3(struct device *dev, int on)
 	struct venus_core *core = dev_get_drvdata(dev);
 	int ret = 0;
 
+	if (!core->res->vcodec_clks_num || !core->res->vcodec0_clks[0])
+		return 0;
+
 	vcodec_control_v3(core, VIDC_SESSION_TYPE_DEC, true);
 
 	if (on == POWER_ON)
@@ -525,6 +528,9 @@ static int venc_power_v3(struct device *dev, int on)
 	struct venus_core *core = dev_get_drvdata(dev);
 	int ret = 0;
 
+	if (!core->res->vcodec_clks_num || !core->res->vcodec1_clks[0])
+		return 0;
+
 	vcodec_control_v3(core, VIDC_SESSION_TYPE_ENC, true);
 
 	if (on == POWER_ON)

-- 
2.56.1

