From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Mon, 30 Nov 2026 20:21:21 +0000
Subject: [PATCH 1/2] regmap: Don't free the bus context when devm init
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-regmap-devm-ctx-v1-1-cfabbeaadee8@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796070081; l=1775;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=O9k7AteiXyotmx4hkyuQ6mt4oU9HN6c9m4N6o6rT0uw=;
 b=SmqbHBJIoOTKiaPzVgm6bTTszhiCEy9pZlndcMnPolMoZLfuWD1sT6jCBfaf2DcxyC7ltZQ67
 9gEgm23x2nUAde5eiwaTBvXxqB7waaJZYaVMtSb56lODQr9Ww9P3gE0
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since the devres is added after __regmap_init(), a failure to add it
runs regmap_exit(), which frees the bus context. Callers that free
their context when __devm_regmap_init() fails (spi-avmm, sch56xx) then
free it twice.

Allocate the devres before __regmap_init() again.

Fixes: b1ef855c6260 ("regmap: Simplify devres handling")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/base/regmap/regmap.c | 20 ++++++++++++--------
 1 file changed, 12 insertions(+), 8 deletions(-)

diff --git a/drivers/base/regmap/regmap.c b/drivers/base/regmap/regmap.c
index 0ba82fcc55bf..b4e07f8d6e91 100644
--- a/drivers/base/regmap/regmap.c
+++ b/drivers/base/regmap/regmap.c
@@ -1212,9 +1212,9 @@ struct regmap *__regmap_init(struct device *dev,
 }
 EXPORT_SYMBOL_GPL(__regmap_init);
 
-static void devm_regmap_release(void *regmap)
+static void devm_regmap_release(struct device *dev, void *res)
 {
-	regmap_exit(regmap);
+	regmap_exit(*(struct regmap **)res);
 }
 
 struct regmap *__devm_regmap_init(struct device *dev,
@@ -1224,17 +1224,21 @@ struct regmap *__devm_regmap_init(struct device *dev,
 				  struct lock_class_key *lock_key,
 				  const char *lock_name)
 {
-	struct regmap *regmap;
-	int ret;
+	struct regmap **ptr, *regmap;
+
+	ptr = devres_alloc(devm_regmap_release, sizeof(*ptr), GFP_KERNEL);
+	if (!ptr)
+		return ERR_PTR(-ENOMEM);
 
 	regmap = __regmap_init(dev, bus, bus_context, config,
 			       lock_key, lock_name);
-	if (IS_ERR(regmap))
+	if (IS_ERR(regmap)) {
+		devres_free(ptr);
 		return regmap;
+	}
 
-	ret = devm_add_action_or_reset(dev, devm_regmap_release, regmap);
-	if (ret)
-		return ERR_PTR(ret);
+	*ptr = regmap;
+	devres_add(dev, ptr);
 
 	return regmap;
 }

-- 
2.55.0

