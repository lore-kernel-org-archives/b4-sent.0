From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 12:12:25 +0000
Subject: [PATCH] fbdev: omapfb: lcd_mipid: Fix leaks of md and the reset
 GPIO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-lcd-mipid-v1-1-a4aab16c4280@gmail.com>
X-B4-Tracking: v=1; b=H4sIACiXGmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3ZzkFN3czILMFF0jY0sLEwNDo5QUi0QloPqCotS0zAqwWdGxEH5
 xaVJWanIJyACl2loA6iGlZW0AAAA=
X-Change-ID: 20261210-lcd-mipid-23984012dd8a
To: deller@gmx.de
Cc: linux-kernel@vger.kernel.org, linux-omap@vger.kernel.org, 
 linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796904744; l=2104;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Mp96th30mjPncMwbZj8iI4n2pKaPzARNPFyI8z0Qsqs=;
 b=xzKq9tShTd9vATgEatq0gNNIGXoAXCa5Hn0eHkpuLN0Qi1LLKnyD/E+lOB3chQca6/TYEU5/x
 KgN43TuyQXwCr+BSsd0AOwv4YrWVPY5VYNkYcWQxJfPcsXM4L1OM5la
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

mipid_spi_probe() allocates md and then gets the reset GPIO. If
gpiod_get() fails, for example with -EPROBE_DEFER, the function returns
without freeing md.

The reset GPIO itself is also never released. It is not put when
mipid_detect() fails, and mipid_spi_remove() frees md without putting
it.

Free md when gpiod_get() fails, and put the reset GPIO on the
mipid_detect() error path and in remove.

Found with a static analysis tool and checked by hand.

Fixes: 767d83361aaa ("Input: ads7846 - Convert to use software nodes")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm (W=1). I don't have the hardware.
---
 drivers/video/fbdev/omap/lcd_mipid.c | 13 +++++++++----
 1 file changed, 9 insertions(+), 4 deletions(-)

diff --git a/drivers/video/fbdev/omap/lcd_mipid.c b/drivers/video/fbdev/omap/lcd_mipid.c
index 72c2a56943c2..cd130a333f66 100644
--- a/drivers/video/fbdev/omap/lcd_mipid.c
+++ b/drivers/video/fbdev/omap/lcd_mipid.c
@@ -560,9 +560,11 @@ static int mipid_spi_probe(struct spi_device *spi)
 
 	/* This will de-assert RESET if active */
 	md->reset = gpiod_get(&spi->dev, "reset", GPIOD_OUT_LOW);
-	if (IS_ERR(md->reset))
-		return dev_err_probe(&spi->dev, PTR_ERR(md->reset),
-				     "no reset GPIO line\n");
+	if (IS_ERR(md->reset)) {
+		r = dev_err_probe(&spi->dev, PTR_ERR(md->reset),
+				  "no reset GPIO line\n");
+		goto free_md;
+	}
 
 	spi->mode = SPI_MODE_0;
 	md->spi = spi;
@@ -571,12 +573,14 @@ static int mipid_spi_probe(struct spi_device *spi)
 
 	r = mipid_detect(md);
 	if (r < 0)
-		goto free_md;
+		goto put_reset;
 
 	omapfb_register_panel(&md->panel);
 
 	return 0;
 
+put_reset:
+	gpiod_put(md->reset);
 free_md:
 	kfree(md);
 	return r;
@@ -589,6 +593,7 @@ static void mipid_spi_remove(struct spi_device *spi)
 	/* Asserts RESET */
 	gpiod_set_value(md->reset, 1);
 	mipid_disable(&md->panel);
+	gpiod_put(md->reset);
 	kfree(md);
 }
 



