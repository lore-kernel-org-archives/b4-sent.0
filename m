From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 18:06:00 +0200
Subject: [PATCH v2 4/5] regmap: Drop failed raw writes from the cache on
 all error paths
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-regmap-drop-failed-write-v2-4-aa7db536fabd@ahmedabdelfattah.dev>
References: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
In-Reply-To: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798128370; l=3633;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=kRDSA50UljjO5E/9YiUiGNgkvZ/dKzxbxthNv0UyJUI=;
 b=6y5E41WRYjFQ+5c7HgVQhEMowgFUSxvaV2mU0ysIuOkNKpRAp5T7KOreeoPVesz/24PUCePXK
 jrw8mQJH4ZtBd38IWXt5xjJbx76zLXv2MErDhZ4medq270VQ4FXHUvH
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cache is only corrected if the first attempt to write to the device
fails. It keeps the new values, which the device never got, if

- the bus does not support gather writes and the write of the linearised
  buffer fails. This is the normal path for block writes on I2C adapters
  without I2C_FUNC_NOSTART,

- the buffer for that write cannot be allocated,

- an asynchronous write cannot be scheduled,

- the page of a windowed register cannot be selected, or

- a write is split at a page boundary and one part fails. The parts
  after it are not sent at all.

regmap_read() then returns these values, and regmap_update_bits() can
skip a write because the cache says that the bits are already set.

Use a common exit that drops all registers that were not written. Parts
of a split write that did reach the device stay in the cache.

Asynchronous writes that are scheduled but fail later still keep the new
values, regmap_async_complete_cb() does not know the registers.

Fixes: 815806e39bf6 ("regmap: drop cache if the bus transfer error")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 drivers/base/regmap/regmap.c | 27 +++++++++++++++++----------
 1 file changed, 17 insertions(+), 10 deletions(-)

diff --git a/drivers/base/regmap/regmap.c b/drivers/base/regmap/regmap.c
index 0f22e3ec24db..9e6aaeb7813a 100644
--- a/drivers/base/regmap/regmap.c
+++ b/drivers/base/regmap/regmap.c
@@ -1786,7 +1786,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 						     win_residue *
 						     map->format.val_bytes, noinc);
 			if (ret != 0)
-				return ret;
+				goto drop;
 
 			reg += win_residue;
 			cache_reg = reg;
@@ -1801,7 +1801,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 
 		ret = _regmap_select_page(map, &reg, range, noinc ? 1 : val_num);
 		if (ret != 0)
-			return ret;
+			goto drop;
 	}
 
 	reg = regmap_reg_addr(map, reg);
@@ -1835,14 +1835,17 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 
 		if (!async) {
 			async = map->bus->async_alloc();
-			if (!async)
-				return -ENOMEM;
+			if (!async) {
+				ret = -ENOMEM;
+				goto drop;
+			}
 
 			async->work_buf = kzalloc(map->format.buf_size,
 						  GFP_KERNEL | GFP_DMA);
 			if (!async->work_buf) {
 				kfree(async);
-				return -ENOMEM;
+				ret = -ENOMEM;
+				goto drop;
 			}
 		}
 
@@ -1878,7 +1881,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 			spin_unlock_irqrestore(&map->async_lock, flags);
 		}
 
-		return ret;
+		goto drop;
 	}
 
 	trace_regmap_hw_write_start(map, reg, val_len / map->format.val_bytes);
@@ -1904,8 +1907,10 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 	if (ret == -ENOTSUPP) {
 		len = map->format.reg_bytes + map->format.pad_bytes + val_len;
 		buf = kzalloc(len, map->alloc_flags);
-		if (!buf)
-			return -ENOMEM;
+		if (!buf) {
+			ret = -ENOMEM;
+			goto drop;
+		}
 
 		memcpy(buf, map->work_buf, map->format.reg_bytes);
 		memcpy(buf + map->format.reg_bytes + map->format.pad_bytes,
@@ -1913,12 +1918,14 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 		ret = map->write(map->bus_context, buf, len);
 
 		kfree(buf);
-	} else if (ret != 0) {
-		regmap_drop_failed_write(map, cache_reg, val_len, noinc);
 	}
 
 	trace_regmap_hw_write_done(map, reg, val_len / map->format.val_bytes);
 
+drop:
+	if (ret != 0)
+		regmap_drop_failed_write(map, cache_reg, val_len, noinc);
+
 	return ret;
 }
 

-- 
2.55.0

