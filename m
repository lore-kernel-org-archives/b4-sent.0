From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:25:50 +0400
Subject: [PATCH 2/2] ASoC: wm8994: Put the MCLK clocks when the codec is
 unbound
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-asoc-v1-2-bd21e3a7a9ae@mbzuai.ac.ae>
References: <20261201-s2p-lpr-asoc-v1-0-bd21e3a7a9ae@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-lpr-asoc-v1-0-bd21e3a7a9ae@mbzuai.ac.ae>
To: Kevin Lu <kevin-lu@ti.com>, Baojun Xu <baojun.xu@ti.com>, 
 Sen Wang <sen@ti.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, Peter Rosin <peda@lysator.liu.se>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Sylwester Nawrocki <s.nawrocki@samsung.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Shenghao Ding <shenghao-ding@ti.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153153; l=1960;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=QpIs9ns+pD8X6wi520sKHeBeiiffXISgpeQxACG8a0U=;
 b=TUGqgjRCLroWkMKp15WfXcHxKd25WBnGNRRmq/9DBDD2mroB5xqmPaNd46jYAw8C/e5vQG2+p
 uHbKfy1vFJUD1NaeoezKwYY3ZdX4mSmNRnPMg1v9gIu/AJZcjMiwPgY
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wm8994_probe() gets MCLK1 and MCLK2 with devm_clk_bulk_get_optional()
on the parent MFD device, but the clk_bulk_data array is in the codec
private data. When the codec is unbound the array is freed while the
devres entry of the parent still points to it, and clk_bulk_put() then
uses the freed array when the parent goes away. Each new codec probe
also adds another entry to the parent.

Get the clocks with clk_bulk_get_optional() and put them from a devm
action of the codec device.

Fixes: 419e2f508336 ("ASoC: wm8994: Add support for setting MCLK clock rate")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/wm8994.c | 15 +++++++++++++--
 1 file changed, 13 insertions(+), 2 deletions(-)

diff --git a/sound/soc/codecs/wm8994.c b/sound/soc/codecs/wm8994.c
index fcaeff208eb7..8134be7277f6 100644
--- a/sound/soc/codecs/wm8994.c
+++ b/sound/soc/codecs/wm8994.c
@@ -4703,6 +4703,13 @@ static const struct snd_soc_component_driver soc_component_dev_wm8994 = {
 	.endianness		= 1,
 };
 
+static void wm8994_put_mclk(void *data)
+{
+	struct wm8994_priv *wm8994 = data;
+
+	clk_bulk_put(ARRAY_SIZE(wm8994->mclk), wm8994->mclk);
+}
+
 static int wm8994_probe(struct platform_device *pdev)
 {
 	struct wm8994_priv *wm8994;
@@ -4720,13 +4727,17 @@ static int wm8994_probe(struct platform_device *pdev)
 	wm8994->mclk[WM8994_MCLK1].id = "MCLK1";
 	wm8994->mclk[WM8994_MCLK2].id = "MCLK2";
 
-	ret = devm_clk_bulk_get_optional(pdev->dev.parent, ARRAY_SIZE(wm8994->mclk),
-					 wm8994->mclk);
+	ret = clk_bulk_get_optional(pdev->dev.parent, ARRAY_SIZE(wm8994->mclk),
+				    wm8994->mclk);
 	if (ret < 0) {
 		dev_err(&pdev->dev, "Failed to get clocks: %d\n", ret);
 		return ret;
 	}
 
+	ret = devm_add_action_or_reset(&pdev->dev, wm8994_put_mclk, wm8994);
+	if (ret < 0)
+		return ret;
+
 	pm_runtime_enable(&pdev->dev);
 	pm_runtime_idle(&pdev->dev);
 

-- 
Git-157)

