From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:30:38 +0400
Subject: [PATCH] media: cec: tegra: Disable the clock after unregistering
 the adapter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d85-v1-1-a47d1802b2d7@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRygiuIhbKlLFAOoikcXfF8
 kv+9wIIeSaBOgng6WThdYnQaQL91C0jKR6iwWSm0NpUSsymhhJVQQ4xtxrREsR68+T4+p6a9rc
 cdqZ+f+dw3w9D3E1dawAAAA==
X-Change-ID: 20261129-s2p-d85-6ef553b155be
To: Hans Verkuil <hverkuil@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Thierry Reding <treding@nvidia.com>, linux-tegra@vger.kernel.org, 
 linux-media@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937440; l=1505;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=BQV0KxIhb2eVSSOx6I7NPGeEUUBbsaBBRx4kY+UUC1Y=;
 b=kS4Xo1gFud9OqnlL4YXtMxFn0LwaEAU97QUlbUsRtBZAGJk3Aa3LIggHfNVVaw4SwK+zvQW/6
 JwguaViP3LCBxAPr8LnKPhWzXF9JehGtudqxr1vKEArZAaRvzjLHlo/
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tegra_cec_remove() disables the CEC clock before it unregisters the
adapter. If the adapter is enabled, cec_unregister_adapter() calls
tegra_cec_adap_enable(false), which writes the CEC registers with the
module clock already off.

Unregister the notifier and the adapter first and disable the clock
last.

Fixes: 9d2d60687c9a ("media: tegra-cec: add Tegra HDMI CEC driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/media/cec/platform/tegra/tegra_cec.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/cec/platform/tegra/tegra_cec.c b/drivers/media/cec/platform/tegra/tegra_cec.c
index cd0f38c88cb4..bd0342673997 100644
--- a/drivers/media/cec/platform/tegra/tegra_cec.c
+++ b/drivers/media/cec/platform/tegra/tegra_cec.c
@@ -452,10 +452,10 @@ static void tegra_cec_remove(struct platform_device *pdev)
 {
 	struct tegra_cec *cec = platform_get_drvdata(pdev);
 
-	clk_disable_unprepare(cec->clk);
-
 	cec_notifier_cec_adap_unregister(cec->notifier, cec->adap);
 	cec_unregister_adapter(cec->adap);
+
+	clk_disable_unprepare(cec->clk);
 }
 
 #ifdef CONFIG_PM

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d85-6ef553b155be

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

