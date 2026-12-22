From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:08:00 +0300
Subject: [PATCH v2 05/10] media: qcom: camss: Fix data-lane check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-5-840b98d8183a@mainlining.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=2169;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=02g/JHapJf4R82CRbDoRjncTQk8IM4gEN+yJUfZmSEI=;
 b=UgL01pU5XzKWmvOMwMlCpcUumaRH44DGCvsI12WC4usZO3OdppRLWMGfdxSd0AY+74eZ0xdVT
 +zg5sQcW8HkC4guGLs1zkRl8L+d66xWRxMQdHhMxSu7hOYiAHCxlzx5
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Relax the upper-bound check in camss_parse_endpoint_node() so that
lane 4 on legacy 2-phase CSIPHY is accepted.

Fixes: ba5752445d3dd69c772560330c812ccb99ad6e18 ("media: qcom: camss: Use data-lanes starting at 1 for new CSIPHY mode")
Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/media/platform/qcom/camss/camss.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index 189f4bada15a..72355d94d952 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -5255,7 +5255,8 @@ static const struct parent_dev_ops vfe_parent_dev_ops = {
 static int camss_parse_endpoint_node(struct device *dev,
 				     struct fwnode_handle *ep,
 				     struct camss_async_subdev *csd,
-				     u8 lane_base)
+				     u8 lane_base,
+				     bool is_2ph)
 {
 	struct csiphy_lanes_cfg *lncfg = &csd->interface.csi2.lane_cfg;
 	struct v4l2_mbus_config_mipi_csi2 *mipi_csi2;
@@ -5290,7 +5291,7 @@ static int camss_parse_endpoint_node(struct device *dev,
 	for (i = 0; i < lncfg->num_data; i++) {
 		u8 lane = mipi_csi2->data_lanes[i];
 
-		if (lane < lane_base || lane - lane_base >= MSM_CSIPHY_MAX_DATA_LANE) {
+		if (lane < lane_base || lane - lane_base >= MSM_CSIPHY_MAX_DATA_LANE + is_2ph) {
 			dev_err(dev, "invalid data-lane %u\n", lane);
 			return -EINVAL;
 		}
@@ -5313,6 +5314,8 @@ static int camss_parse_ports(struct camss *camss)
 	struct device *dev = camss->dev;
 	struct fwnode_handle *fwnode = dev_fwnode(dev);
 	u8 lane_base = camss->legacy_phy ? 0 : 1;
+	bool is_2ph = camss->legacy_phy &&
+		      camss->res->csiphy_res[0].csiphy.hw_ops == &csiphy_ops_2ph_1_0;
 	int ret;
 
 	fwnode_graph_for_each_endpoint_scoped(fwnode, ep) {
@@ -5356,7 +5359,7 @@ static int camss_parse_ports(struct camss *camss)
 		if (IS_ERR(csd))
 			return PTR_ERR(csd);
 
-		ret = camss_parse_endpoint_node(dev, ep, csd, lane_base);
+		ret = camss_parse_endpoint_node(dev, ep, csd, lane_base, is_2ph);
 		if (ret < 0)
 			return ret;
 	}

-- 
2.56.1

