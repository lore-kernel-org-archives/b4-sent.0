From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:22:06 +0000
Subject: [PATCH v2 2/3] media: qcom: camss: Vote interconnect bandwidth on
 SDM845
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-camss-sdm845-icc-v2-2-eecdfc9d4822@enser.io>
References: <20261224-b4-camss-sdm845-icc-v2-0-eecdfc9d4822@enser.io>
In-Reply-To: <20261224-b4-camss-sdm845-icc-v2-0-eecdfc9d4822@enser.io>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>
Cc: Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Robert Foss <rfoss@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082525; l=2095;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=w1cLEiUCuaToOVcIgNeXC8pwmHx24d/HcWjGWGQeado=;
 b=KtGqNPhQLI8lyuD0FJThfhNvlHz+jaoL4GW9Ixj8+jXGUxfOwBe3KA1FXr5ppydqQA7EXOF66
 V5McLpy78A6DzzDvI8YvqqhsZdKM9J0OLxeiIrMx5XpDpI6UyWIhvU2
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sdm845_resources has no icc_res, so CAMSS on SDM845 never votes for
memory bandwidth. Its camnoc masters get whatever other clients of the
mmss_noc to mem_noc path hold, in practice the display, and with the
display off capture stalls. On a OnePlus 6T (IMX519, 1920x1080 RAW10),
ten 100-frame captures each:

  display on:   10 of 10 complete
  display off:   2 of 10 complete, 8 stall after 0-1 frames

Vote on the AHB path and the first HF port, with the values sm6150 and
sc7280 use. Like sm6150, the binding also describes the second HF port
and the SF port, but capture through VFE0 and VFE1 completes without a
vote on either, and voting them too doubles the DDR bandwidth CAMSS
asks for while streaming. As on the other SoCs, the votes are applied at
runtime resume and dropped at runtime suspend, and a device tree
without interconnects gets no votes, as before.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/media/platform/qcom/camss/camss.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index 189f4bada15a..0009ff6e5bd8 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -1758,6 +1758,19 @@ static const struct camss_subdev_resources vfe_res_845[] = {
 	}
 };
 
+static const struct resources_icc icc_res_845[] = {
+	{
+		.name = "ahb",
+		.icc_bw_tbl.avg = 38400,
+		.icc_bw_tbl.peak = 76800,
+	},
+	{
+		.name = "hf_0",
+		.icc_bw_tbl.avg = 2097152,
+		.icc_bw_tbl.peak = 2097152,
+	},
+};
+
 static const struct camss_subdev_resources csiphy_res_sm6150[] = {
 	/* CSIPHY0 */
 	{
@@ -6323,6 +6336,8 @@ static const struct camss_resources sdm845_resources = {
 	.csiphy_res = csiphy_res_845,
 	.csid_res = csid_res_845,
 	.vfe_res = vfe_res_845,
+	.icc_res = icc_res_845,
+	.icc_path_num = ARRAY_SIZE(icc_res_845),
 	.csiphy_num = ARRAY_SIZE(csiphy_res_845),
 	.csid_num = ARRAY_SIZE(csid_res_845),
 	.vfe_num = ARRAY_SIZE(vfe_res_845),

-- 
2.56.1

