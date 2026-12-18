From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:50 +0200
Subject: [PATCH v16 24/70] pmdomain: qcom: cpr-common: look the frequency
 up in the consumer's speed bin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-24-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2311;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=8vd9lwMdtsHcTPHaayDFX+UxBcde7y9vsUETTSbh7W0=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2w3xyBpyL8ysLIfOIS/CGXLBNEZCJnetroS
 qw/tsE151OJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9sAAKCRCLPIo+Aiko
 1TjaCACJtEdLV0g2J0cMufe4u0CLYnyB2uBV9wR9WeSQ4b1cC2yt2Zk8CU0gsK1el88yoUp8vw2
 cSmQPMYmKviX5o+RyuwolOihc9HNHS6RKvVnMN6zZt4iu+3Bg1l/e7BsOSo1aB+iX8okgP4ypl4
 9u9s+IY67MeGfOdvXuqX7TmbFdI7uyU+cnfcGSm6sVDzX7gi3hi6kNbXCLNdKQrCS5wG3WUtOPQ
 bNH45SZ+aHD23ez4hVmbspFOFzTn7OjJUMXbMOdpJKg/FKlwDuiwTuWnTB2k5G0FKfZfUIF7NX5
 pxrGKtRj6dTshxwSjqkTECARXbfKJKM2UOQHdWkm4c/LsWTI
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cpr_get_opp_hz_for_req() returns the rate of the first consumer OPP node
requiring a given CPR level. With per-speed-bin CPU OPP tables, the same
level can be required by OPPs of several bins at different rates, and
the first node found may belong to a bin this part doesn't have. The
corner then gets the wrong frequency and its interpolated voltage is
wrong.

Only accept the node the consumer actually kept for this part, when the
consumer's OPP table has been populated.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr-common.c | 29 +++++++++++++++++++++++++----
 1 file changed, 25 insertions(+), 4 deletions(-)

diff --git a/drivers/pmdomain/qcom/cpr-common.c b/drivers/pmdomain/qcom/cpr-common.c
index 35724815147f..af8d15355ece 100644
--- a/drivers/pmdomain/qcom/cpr-common.c
+++ b/drivers/pmdomain/qcom/cpr-common.c
@@ -234,6 +234,7 @@ u64 cpr_get_opp_hz_for_req(struct dev_pm_opp *ref,
 	struct device_node *ref_np __free(device_node) = NULL;
 	struct device_node *desc_np __free(device_node) =
 		dev_pm_opp_of_get_opp_desc_node(cpu_dev);
+	bool filter;
 
 	if (!desc_np)
 		return 0;
@@ -242,16 +243,36 @@ u64 cpr_get_opp_hz_for_req(struct dev_pm_opp *ref,
 	if (!ref_np)
 		return 0;
 
+	filter = dev_pm_opp_get_opp_count(cpu_dev) > 0;
+
 	for_each_available_child_of_node_scoped(desc_np, child_np) {
 		struct device_node *child_req_np __free(device_node) =
 			of_parse_phandle(child_np, "required-opps", 0);
+		struct device_node *opp_np;
+		struct dev_pm_opp *opp;
+		u64 rate = 0;
 
-		if (child_req_np == ref_np) {
-			u64 rate = 0;
+		if (child_req_np != ref_np)
+			continue;
 
-			of_property_read_u64(child_np, "opp-hz", &rate);
+		of_property_read_u64(child_np, "opp-hz", &rate);
+		if (!filter)
+			return rate;
+
+		/*
+		 * Speed bins may map different frequencies to the same level,
+		 * or the same frequency to different levels: only the OPP the
+		 * consumer kept for this part counts.
+		 */
+		opp = dev_pm_opp_find_freq_exact(cpu_dev, rate, true);
+		if (IS_ERR(opp))
+			continue;
+
+		opp_np = dev_pm_opp_get_of_node(opp);
+		dev_pm_opp_put(opp);
+		of_node_put(opp_np);
+		if (opp_np == child_np)
 			return rate;
-		}
 	}
 
 	return 0;

-- 
2.47.3

