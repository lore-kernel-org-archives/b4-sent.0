From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Tue, 22 Dec 2026 16:10:42 +0200
Subject: [PATCH 2/3] regmap: Drop failed raw writes from the cache on all
 error paths
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-regmap-drop-failed-write-v1-2-7a0782c6d469@ahmedabdelfattah.dev>
References: <20261222-regmap-drop-failed-write-v1-0-7a0782c6d469@ahmedabdelfattah.dev>
In-Reply-To: <20261222-regmap-drop-failed-write-v1-0-7a0782c6d469@ahmedabdelfattah.dev>
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797948649; l=2753;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=2KEUvrt2xsSPsdViQcGLtLyIt0PlOBMuBZZ8u2DsMx4=;
 b=0bdhOYn333EMgkll0FlWUimPlXggzH5CiDOqxNxoQhmO+oc/npMwvfejxTPQA51qSjTuRpvYb
 A5V/ktzaTrHAS/lDJ3tDnjD3uK6YVdiBvynmLGic0z0emd4WDIUsqUQ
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

- the page of a windowed register cannot be selected, or

- a write is split at a page boundary and one part fails. The parts
  after it are not sent at all.

regmap_read() then returns these values, and regmap_update_bits() can
skip a write because the cache says that the bits are already set.

Use a common exit that drops all registers that were not written. Parts
of a split write that did reach the device stay in the cache.

Asynchronous writes are not changed, they still keep the new values.

Fixes: 815806e39bf6 ("regmap: drop cache if the bus transfer error")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 drivers/base/regmap/regmap.c | 16 ++++++++++------
 1 file changed, 10 insertions(+), 6 deletions(-)

diff --git a/drivers/base/regmap/regmap.c b/drivers/base/regmap/regmap.c
index ead1e9bba8ea..c6921ef5c5c4 100644
--- a/drivers/base/regmap/regmap.c
+++ b/drivers/base/regmap/regmap.c
@@ -1783,7 +1783,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 						     win_residue *
 						     map->format.val_bytes, noinc);
 			if (ret != 0)
-				return ret;
+				goto drop;
 
 			reg += win_residue;
 			cache_reg = reg;
@@ -1798,7 +1798,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 
 		ret = _regmap_select_page(map, &reg, range, noinc ? 1 : val_num);
 		if (ret != 0)
-			return ret;
+			goto drop;
 	}
 
 	reg = regmap_reg_addr(map, reg);
@@ -1901,8 +1901,10 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 	if (ret == -ENOTSUPP) {
 		len = map->format.reg_bytes + map->format.pad_bytes + val_len;
 		buf = kzalloc(len, GFP_KERNEL);
-		if (!buf)
-			return -ENOMEM;
+		if (!buf) {
+			ret = -ENOMEM;
+			goto drop;
+		}
 
 		memcpy(buf, map->work_buf, map->format.reg_bytes);
 		memcpy(buf + map->format.reg_bytes + map->format.pad_bytes,
@@ -1910,12 +1912,14 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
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

