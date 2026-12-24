From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 18:05:59 +0200
Subject: [PATCH v2 3/5] regmap: Drop the right registers when a raw write
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-regmap-drop-failed-write-v2-3-aa7db536fabd@ahmedabdelfattah.dev>
References: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
In-Reply-To: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798128370; l=3622;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=R/0PW9m5RTbbRQ4CWVceFCVmW9/uQXLu33RKegt6Ues=;
 b=LxPMHHCelaZ3+pl6yxi9uN8F+v3ya3jaeOYzVmWBj4cIoMCu8kuCoMcge1K6KrCv7pAof2949
 OInFnnukvQRDAUadE9f6gsnjzfsbGPBDXgpYRyvWpjqCYT7RvP9xWDG
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

_regmap_raw_write_impl() updates the cache before it writes to the
device. If the write fails, it drops reg to reg + 1 from the cache, so
that the next read asks the device. This is the wrong range in three ways:

- The last argument of drop() is the last register to drop, so a failed
  write of register 2 drops register 3 as well. The cached value of
  register 3 was fine, and regcache_sync() no longer restores it.

- A raw write can cover many registers, but only the first two are
  dropped. The others keep values that the device never got.

- reg is a device address at this point: the page, reg_base and
  reg_shift have already been applied. With any of these the wrong
  registers are dropped, and the ones that failed keep the new values.

Remember the register before it is translated, and drop exactly the
registers that the failed write covered.

Fixes: 815806e39bf6 ("regmap: drop cache if the bus transfer error")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 drivers/base/regmap/regmap.c | 35 +++++++++++++++++++++++++++++------
 1 file changed, 29 insertions(+), 6 deletions(-)

diff --git a/drivers/base/regmap/regmap.c b/drivers/base/regmap/regmap.c
index 74bf3b4df2bd..0f22e3ec24db 100644
--- a/drivers/base/regmap/regmap.c
+++ b/drivers/base/regmap/regmap.c
@@ -1696,10 +1696,33 @@ static unsigned int regmap_reg_addr(struct regmap *map, unsigned int reg)
 	return reg;
 }
 
+/*
+ * The cache is updated before the device.  If the device write fails we don't
+ * know what the registers hold, so forget the new values.
+ */
+static void regmap_drop_failed_write(struct regmap *map, unsigned int reg,
+				     size_t val_len, bool noinc)
+{
+	unsigned int last = reg;
+
+	if (map->cache_bypass || !map->format.parse_val)
+		return;
+
+	if (!noinc)
+		last += regmap_get_offset(map, val_len / map->format.val_bytes - 1);
+
+	/* regcache_drop_region() takes lock that we already have,
+	 * thus call map->cache_ops->drop() directly
+	 */
+	if (map->cache_ops && map->cache_ops->drop)
+		map->cache_ops->drop(map, reg, last);
+}
+
 static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 				  const void *val, size_t val_len, bool noinc)
 {
 	struct regmap_range_node *range;
+	unsigned int cache_reg;
 	unsigned long flags;
 	void *work_val;
 	void *buf;
@@ -1743,6 +1766,9 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 		}
 	}
 
+	/* reg becomes a device address below, the cache needs the original */
+	cache_reg = reg;
+
 	range = _regmap_range_lookup(map, reg);
 	if (range) {
 		int val_num = val_len / map->format.val_bytes;
@@ -1763,6 +1789,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 				return ret;
 
 			reg += win_residue;
+			cache_reg = reg;
 			val_num -= win_residue;
 			val += win_residue * map->format.val_bytes;
 			val_len -= win_residue * map->format.val_bytes;
@@ -1886,12 +1913,8 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 		ret = map->write(map->bus_context, buf, len);
 
 		kfree(buf);
-	} else if (ret != 0 && !map->cache_bypass && map->format.parse_val) {
-		/* regcache_drop_region() takes lock that we already have,
-		 * thus call map->cache_ops->drop() directly
-		 */
-		if (map->cache_ops && map->cache_ops->drop)
-			map->cache_ops->drop(map, reg, reg + 1);
+	} else if (ret != 0) {
+		regmap_drop_failed_write(map, cache_reg, val_len, noinc);
 	}
 
 	trace_regmap_hw_write_done(map, reg, val_len / map->format.val_bytes);

-- 
2.55.0

