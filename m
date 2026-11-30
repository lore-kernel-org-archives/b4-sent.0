From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Mon, 30 Nov 2026 20:21:22 +0000
Subject: [PATCH 2/2] regmap: mmio: Free the context if regmap init fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-regmap-devm-ctx-v1-2-cfabbeaadee8@gmail.com>
References: <20261130-regmap-devm-ctx-v1-0-cfabbeaadee8@gmail.com>
In-Reply-To: <20261130-regmap-devm-ctx-v1-0-cfabbeaadee8@gmail.com>
To: Mark Brown <broonie@kernel.org>
Cc: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 linux-kernel@vger.kernel.org, driver-core@lists.linux.dev, 
 Guenter Roeck <linux@roeck-us.net>, linux-hwmon@vger.kernel.org, 
 Xu Yilun <yilun.xu@intel.com>, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796070081; l=1946;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=2ks5NTL22DBm9SXl9sr8SKF21OinyVhmA3II7pqSs0U=;
 b=ejXe4X0xNrT4fOOLLG7qFAgMHoSMXYXkci/jQvxt9iXH59aymrrDzUuBdTGfV4rHononP8QQQ
 trE9O4bt8N8BYC3Beb6JenhK2823S6ib7uVJA2RhRKZpZHdCaoRHB6i
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MMIO context is freed only by regmap_exit(), so it leaks, together
with its prepared clock, when __regmap_init() or __devm_regmap_init()
fails. Free it on that error.

The devm part needs the previous patch: without it a failed devres
add has already freed the context.

Fixes: 45f5ff8107a8 ("regmap: add MMIO bus support")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/base/regmap/regmap-mmio.c | 18 ++++++++++++++----
 1 file changed, 14 insertions(+), 4 deletions(-)

diff --git a/drivers/base/regmap/regmap-mmio.c b/drivers/base/regmap/regmap-mmio.c
index 6adbc950877c..a7eeb9498cd2 100644
--- a/drivers/base/regmap/regmap-mmio.c
+++ b/drivers/base/regmap/regmap-mmio.c
@@ -559,13 +559,18 @@ struct regmap *__regmap_init_mmio_clk(struct device *dev, const char *clk_id,
 				      const char *lock_name)
 {
 	struct regmap_mmio_context *ctx;
+	struct regmap *map;
 
 	ctx = regmap_mmio_gen_context(dev, clk_id, regs, config);
 	if (IS_ERR(ctx))
 		return ERR_CAST(ctx);
 
-	return __regmap_init(dev, &regmap_mmio, ctx, config,
-			     lock_key, lock_name);
+	map = __regmap_init(dev, &regmap_mmio, ctx, config,
+			    lock_key, lock_name);
+	if (IS_ERR(map))
+		regmap_mmio_free_context(ctx);
+
+	return map;
 }
 EXPORT_SYMBOL_GPL(__regmap_init_mmio_clk);
 
@@ -577,13 +582,18 @@ struct regmap *__devm_regmap_init_mmio_clk(struct device *dev,
 					   const char *lock_name)
 {
 	struct regmap_mmio_context *ctx;
+	struct regmap *map;
 
 	ctx = regmap_mmio_gen_context(dev, clk_id, regs, config);
 	if (IS_ERR(ctx))
 		return ERR_CAST(ctx);
 
-	return __devm_regmap_init(dev, &regmap_mmio, ctx, config,
-				  lock_key, lock_name);
+	map = __devm_regmap_init(dev, &regmap_mmio, ctx, config,
+				 lock_key, lock_name);
+	if (IS_ERR(map))
+		regmap_mmio_free_context(ctx);
+
+	return map;
 }
 EXPORT_SYMBOL_GPL(__devm_regmap_init_mmio_clk);
 

-- 
2.55.0

