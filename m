From: Devon Openheim <devopenm@proton.me>
Date: Thu, 24 Dec 2026 08:50:20 +0100
Subject: [PATCH v3 3/6] media: venus: pm_helpers: support OPP power domain
 on v1/v3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-msm8937-venus-v3-3-9e01cb0176b4@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798098618; l=3027;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=6zvrxuoP0d0tKQ29uHupCsPQgXf79rlv1n6JSZLOOnU=;
 b=vX2pOoY3KpiCh9dX3dpYOMctdAF6HfZqH3FX+0EK0c9e0cg0UIPppam/RafGOBQPEWOsCaJcW
 O6Cac6Yx40MDmwVeOYyWwSkSV98Wc7EO9/HPVgpqfCTYczS2U05/+Gw
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Attach opp_pmdomain (with PD_FLAG_DEV_LINK_ON | PD_FLAG_REQUIRED_OPP)
and register the device tree OPP table via devm_pm_opp_of_add_table()
in core_get_v1() when res->opp_pmdomain is set. Because
PD_FLAG_REQUIRED_OPP requires operating-points-v2 with required-opps
to be present in device tree, no dynamic OPP fallback is needed and
core_get_v4() is left untouched.

In core_power_v1():
- On POWER_ON, restore the lowest enabled OPP vote via
  dev_pm_opp_find_freq_ceil() and dev_pm_opp_set_rate() before enabling
  the vcodec power domains and clocks, and drop it in the error unwind
  path if bring-up fails.
- On POWER_OFF, drop the performance state vote with
  dev_pm_opp_set_rate(core->dev, 0) after core_clks_disable() and
  vcodec_domains_disable() so the power domain voltage is not lowered
  while clocks or GDSCs are still active.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/media/platform/qcom/venus/pm_helpers.c | 40 +++++++++++++++++++++++++-
 1 file changed, 39 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/venus/pm_helpers.c b/drivers/media/platform/qcom/venus/pm_helpers.c
index 6031c3670..8f9ed9620 100644
--- a/drivers/media/platform/qcom/venus/pm_helpers.c
+++ b/drivers/media/platform/qcom/venus/pm_helpers.c
@@ -343,6 +343,23 @@ static int core_get_v1(struct venus_core *core)
 	if (ret)
 		return ret;
 
+	if (res->opp_pmdomain) {
+		const struct dev_pm_domain_attach_data opp_pd_data = {
+			.pd_names = res->opp_pmdomain,
+			.num_pd_names = res->opp_pmdomain_num,
+			.pd_flags = PD_FLAG_DEV_LINK_ON | PD_FLAG_REQUIRED_OPP,
+		};
+
+		ret = devm_pm_domain_attach_list(dev, &opp_pd_data,
+						 &core->opp_pmdomain);
+		if (ret < 0)
+			return ret;
+
+		ret = devm_pm_opp_of_add_table(dev);
+		if (ret)
+			return ret;
+	}
+
 	if (!res->vcodec_pmdomains)
 		return 0;
 
@@ -425,9 +442,23 @@ static int core_power_v1(struct venus_core *core, int on)
 	int ret = 0;
 
 	if (on == POWER_ON) {
+		if (core->opp_pmdomain) {
+			unsigned long freq = 0;
+			struct dev_pm_opp *opp;
+
+			opp = dev_pm_opp_find_freq_ceil(core->dev, &freq);
+			if (IS_ERR(opp))
+				return PTR_ERR(opp);
+			dev_pm_opp_put(opp);
+
+			ret = dev_pm_opp_set_rate(core->dev, freq);
+			if (ret)
+				return ret;
+		}
+
 		ret = vcodec_domains_enable(core);
 		if (ret)
-			return ret;
+			goto fail_opp;
 
 		ret = core_clks_enable(core);
 		if (ret)
@@ -451,6 +482,10 @@ static int core_power_v1(struct venus_core *core, int on)
 		}
 		core_clks_disable(core);
 		vcodec_domains_disable(core);
+
+		/* Drop the performance state vote */
+		if (core->opp_pmdomain)
+			dev_pm_opp_set_rate(core->dev, 0);
 	}
 
 	return 0;
@@ -461,6 +496,9 @@ static int core_power_v1(struct venus_core *core, int on)
 	core_clks_disable(core);
 fail_pmdomains:
 	vcodec_domains_disable(core);
+fail_opp:
+	if (core->opp_pmdomain)
+		dev_pm_opp_set_rate(core->dev, 0);
 	return ret;
 }
 

-- 
2.56.1

