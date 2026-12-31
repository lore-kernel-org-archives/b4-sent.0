From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Thu, 31 Dec 2026 14:41:20 +0800
Subject: [PATCH] iio: adc: imx8qxp-adc: clamp the FIFO count in
 imx8qxp_adc_isr()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-imx8qxp-adc-fifo-count-v1-1-ca11d576d67d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAA/5NWsC/3WMQQ7CIBBFr9LM2kmAGlK9inEBdLBjIlRoG5Kmd
 xd07fL9vP92yJSYMly7HRJtnDmGCvLUgZtMeBDyWBmUUFqqXiK/yvAuM5rRoWcf0cU1LKgH54W
 /9GdhNNTznMhz+YZv9x/n1T7JLa3WDGsyoU0muKlNf7rNguP4AC8HxTKoAAAA
X-Change-ID: 20261231-imx8qxp-adc-fifo-count-68cf0f9340a6
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, imx@lists.linux.dev, 
 Maoyi Xie <maoyixie.tju@gmail.com>, Cai Huoqing <cai.huoqing@linux.dev>, 
 Sascha Hauer <s.hauer@pengutronix.de>, Frank Li <Frank.Li@nxp.com>, 
 Haibo Chen <haibo.chen@nxp.com>, linux-arm-kernel@lists.infradead.org, 
 linux-iio@vger.kernel.org, Fabio Estevam <festevam@gmail.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798699280; l=1370;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=OxANk40rx6Xp2IqVXX5qg6xHm4fi/+wZwIRmju/FJtk=;
 b=hxvyggFBU95qvhBkhnkhmDWs3SRDCMdFfPYAbJY0Y1JdT40YDYcOzj/fEZdAUtTz0W19E5hkr
 Yc3rA8jTK++Cf1Je+6tVwFThWRAkr98i16g9bxC3q/bp/huArTutjPF
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

imx8qxp_adc_isr() reads the 5-bit FCOUNT field of the FCTRL register
and stores that many RESFIFO entries in adc->fifo[]. The array has
IMX8QXP_ADC_MAX_FIFO_SIZE (16) entries and is the last member of the
private data, so a count of 17 to 31 writes up to 60 bytes past it.
This needs an ADC that reports more than 16 entries.

Clamp the count to the size of adc->fifo.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool and compile-tested only
with W=1.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/adc/imx8qxp-adc.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/iio/adc/imx8qxp-adc.c b/drivers/iio/adc/imx8qxp-adc.c
index d7cc9774359e..b5ef5cc6a87c 100644
--- a/drivers/iio/adc/imx8qxp-adc.c
+++ b/drivers/iio/adc/imx8qxp-adc.c
@@ -269,6 +269,7 @@ static irqreturn_t imx8qxp_adc_isr(int irq, void *dev_id)
 
 	fifo_count = FIELD_GET(IMX8QXP_ADC_FCTRL_FCOUNT_MASK,
 			       readl(adc->regs + IMX8QXP_ADR_ADC_FCTRL));
+	fifo_count = min(fifo_count, ARRAY_SIZE(adc->fifo));
 
 	for (i = 0; i < fifo_count; i++)
 		adc->fifo[i] = FIELD_GET(IMX8QXP_ADC_RESFIFO_VAL_MASK,

---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261231-imx8qxp-adc-fifo-count-68cf0f9340a6

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

