From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sun, 29 Nov 2026 18:58:22 +0000
Subject: [PATCH] ASoC: rockchip: i2s-tdm: Mark the device active before
 enabling runtime PM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-i2s-tdm-rpm-v1-1-d81d9818be1c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxA0atI1gZMFEd7FXFhNWoErUympSDe3
 WldvsX/B5h4FYNHcoCXj5q+tghKE+jnbpsEdYgGzrgk4hqVDcOwot9XdBXX+ehcQVRCLHYvo37
 /t6a9be/nIn34LeA8L2ORM+RvAAAA
X-Change-ID: 20261129-i2s-tdm-rpm-78293f774116
To: Nicolas Frattaroli <frattaroli.nicolas@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Heiko Stuebner <heiko@sntech.de>
Cc: linux-rockchip@lists.infradead.org, linux-sound@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795978701; l=2202;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=pO1tBUw28KxbLbE/15HBQJKKt9HNLjtrdoiyddvuUfI=;
 b=CzXF0VTikmQz0xSs3IYnieO+/7CFvVL6U7W2QDdVTNvncgdTJmXpIyWZp8f+oqojhDI6oOKUA
 xt5nJS7ECBEAoArVv4felrDB+9ACLaXb0S8ObLyYSFij69I2aWcAY5d
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Probe enables hclk and the mclks but leaves the runtime PM status
suspended. The probe error path then skips i2s_tdm_runtime_suspend()
and leaks the mclk enables, and the first runtime resume enables all
clocks a second time, so they never turn off.

Set the device active before pm_runtime_enable() and release the clocks
on error only through i2s_tdm_runtime_suspend(), after
pm_runtime_disable() has finished any suspend in flight.

Fixes: 081068fd6414 ("ASoC: rockchip: add support for i2s-tdm controller")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

Found by the Sashiko review of the earlier i2s-tdm series.

Tested on 7.3 on an Orange Pi 5 (RK3588S): failslab on unbind/bind of
both I2S controllers. Probe failures in the PCM and component
registration run i2s_tdm_runtime_suspend() and every clock enable count
returns to its unbound value. Without the patch each rebind leaks the
probe's enables (mclk +2, hclk +1 on fddf0000).
---
 sound/soc/rockchip/rockchip_i2s_tdm.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/sound/soc/rockchip/rockchip_i2s_tdm.c b/sound/soc/rockchip/rockchip_i2s_tdm.c
index 023d603d27e7..a1c1ad84945e 100644
--- a/sound/soc/rockchip/rockchip_i2s_tdm.c
+++ b/sound/soc/rockchip/rockchip_i2s_tdm.c
@@ -1407,6 +1407,7 @@ static int rockchip_i2s_tdm_probe(struct platform_device *pdev)
 		goto err_disable_hclk;
 	}
 
+	pm_runtime_set_active(&pdev->dev);
 	pm_runtime_enable(&pdev->dev);
 
 	regmap_update_bits(i2s_tdm->regmap, I2S_DMACR, I2S_DMACR_TDL_MASK,
@@ -1437,9 +1438,10 @@ static int rockchip_i2s_tdm_probe(struct platform_device *pdev)
 	return 0;
 
 err_suspend:
+	pm_runtime_disable(&pdev->dev);
 	if (!pm_runtime_status_suspended(&pdev->dev))
 		i2s_tdm_runtime_suspend(&pdev->dev);
-	pm_runtime_disable(&pdev->dev);
+	return ret;
 
 err_disable_hclk:
 	clk_disable_unprepare(i2s_tdm->hclk);

---
base-commit: 626d2233d48884f22c16011a6e44f905824bd8e0
change-id: 20261129-i2s-tdm-rpm-78293f774116

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

