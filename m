From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:11:31 +0000
Subject: [PATCH] cpufreq: mediatek: disable OPPs above the SoC's Vproc
 limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-mtk-cpufreq-opp-limit-v1-1-8df5e4db29bf@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOyw7CIBBFf6WZtRMtwUf8FeMCcCqjFhCoqWn4d
 0Hj8tzc1wKJIlOCY7dApBcn9q5Cv+rAWOWuhHypDGIjdr3oD6gljvmOJkxDpCf6EPDBI2ckI/V
 WStqTNlDjIdLA87f6dP5xmvSNTG59zaFVItRROWOb1HDtaM74H2smyyn7+G4HSykfBvjuD7AAA
 AA=
X-Change-ID: 20261218-b4-mtk-cpufreq-opp-limit-ec4b544e7ebc
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840701; l=2984;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=3MLUcjsv0beOD9BqLJxp/wBPpzDpqB7ssTIenWqH4jc=;
 b=CbnIWWh67tGoI4URJ1KnQwbkSgV0HH5dDMvs4fEcxjsDSZa4k41K2EWXx7igFzqqTCbcWpPzl
 KzEBM/DAqPSDo7P/lehvOXBjoZfszrL5hcg1KBBCcskhHRiW/Xo0+EX
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver limits every Vproc request to the SoC's proc_max_volt. For an
OPP with a higher voltage it asks the regulator core for min_uV > max_uV,
and regulator_check_voltage() answers with BUG_ON().

Such an OPP is a device tree mistake, but it should not crash the kernel.
Disable these OPPs when the table is loaded and print a warning for each,
so that the rest of the table stays usable.

No in-tree MediaTek OPP table has an entry above its SoC's limit, so
nothing changes for them.

Found while adding support for MT8135, which is not in mainline yet and
has a limit of 1.25 V. An OPP at 1.275 V crashed the kernel during boot.
With this patch the kernel boots and disables that OPP.

Prepared with help from an AI coding assistant.

Fixes: bffcd33313dc ("cpufreq: mediatek: Record previous target vproc value")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an Amazon Fire HD 7 (2014, MT8135) running next-20261218 with
further MT8135 patches that are not posted yet. The kernel was started by
kexec from the vendor 3.10 kernel; a cold boot was not tested.
---
 drivers/cpufreq/mediatek-cpufreq.c | 29 +++++++++++++++++++++++++++++
 1 file changed, 29 insertions(+)

diff --git a/drivers/cpufreq/mediatek-cpufreq.c b/drivers/cpufreq/mediatek-cpufreq.c
index b3d059a2e42d..cefc644e7962 100644
--- a/drivers/cpufreq/mediatek-cpufreq.c
+++ b/drivers/cpufreq/mediatek-cpufreq.c
@@ -381,6 +381,33 @@ static struct device *of_get_cci(struct device *cpu_dev)
 	return &pdev->dev;
 }
 
+/*
+ * Every Vproc request is bounded above by proc_max_volt, and the regulator core
+ * treats a target above its bound as a bug, from the cpufreq governor's thread
+ * with the regulator lock held. Refuse such an OPP when the table is loaded.
+ */
+static void mtk_cpufreq_disable_overvolt_opps(struct mtk_cpu_dvfs_info *info)
+{
+	unsigned long max_uv = info->soc_data->proc_max_volt;
+	struct dev_pm_opp *opp;
+	unsigned long rate, uv;
+
+	for (rate = 0;; rate++) {
+		opp = dev_pm_opp_find_freq_ceil(info->cpu_dev, &rate);
+		if (IS_ERR(opp))
+			break;
+		uv = dev_pm_opp_get_voltage(opp);
+		dev_pm_opp_put(opp);
+
+		if (uv <= max_uv)
+			continue;
+		dev_warn(info->cpu_dev,
+			 "%lu Hz needs %lu uV, above the %lu uV limit: disabled\n",
+			 rate, uv, max_uv);
+		dev_pm_opp_disable(info->cpu_dev, rate);
+	}
+}
+
 static int mtk_cpu_dvfs_info_init(struct mtk_cpu_dvfs_info *info, int cpu)
 {
 	struct device *cpu_dev;
@@ -464,6 +491,8 @@ static int mtk_cpu_dvfs_info_init(struct mtk_cpu_dvfs_info *info, int cpu)
 		goto out_disable_sram_reg;
 	}
 
+	mtk_cpufreq_disable_overvolt_opps(info);
+
 	ret = clk_prepare_enable(info->cpu_clk);
 	if (ret) {
 		dev_err_probe(cpu_dev, ret, "cpu%d: failed to enable cpu clk\n", cpu);

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-mtk-cpufreq-opp-limit-ec4b544e7ebc

Best regards,
--  
Erik Peterson <emcp@enser.io>

