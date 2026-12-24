From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 18:05:57 +0200
Subject: [PATCH v2 1/5] regmap: Use the map's allocation flags when writing
 registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-regmap-drop-failed-write-v2-1-aa7db536fabd@ahmedabdelfattah.dev>
References: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
In-Reply-To: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798128370; l=2479;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=kNEGIYF9leLx1U9dszdds0C47zZUEjJRIrJomjAFMhk=;
 b=DASbwhbAsbx8XSdYs+BU2hYrizZiADeAtiWStrf6pesj6Kr3v44TPmZ6uaAmbq23mkC47nF96
 HqSIPGf7Q79CjOCViPow3MFgDbhS8MQ8PRpFKzcThXrFar5ThV9iZ5D
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Maps with fast_io use a spinlock, and map->alloc_flags is GFP_ATOMIC for
them. Three places that allocate with this lock held use GFP_KERNEL
instead:

- _regmap_raw_write_impl(), for the linearised buffer if the bus does not
  support gather writes,

- _regmap_raw_multi_reg_write(), for its buffer, and

- _regmap_multi_reg_write(), for the copy of the register sequence.

I did not find a driver that gets there with fast_io set. The KUnit test
added later in this series does, with a raw RAM regmap that refuses
gather writes:

  BUG: sleeping function called from invalid context at include/linux/sched/mm.h:322
  in_atomic(): 1, irqs_disabled(): 1, non_block: 0, pid: 1175, name: kunit_try_catch
  ...
   __kmalloc_noprof+0x2f3/0x630
   _regmap_raw_write_impl+0x11c9/0x1ed0
   _regmap_raw_write+0x127/0x360
   regmap_raw_write+0x158/0x2f0
   raw_write_error+0x3e9/0xa10

Use map->alloc_flags. The asynchronous path uses GFP_KERNEL too, but only
SPI implements it, and that is not a fast_io bus.

Fixes: b4a21fc275e9 ("regmap: Allocate buffers with GFP_ATOMIC when fast_io == true")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 drivers/base/regmap/regmap.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/base/regmap/regmap.c b/drivers/base/regmap/regmap.c
index 7f816876f7d8..b6806187fa7f 100644
--- a/drivers/base/regmap/regmap.c
+++ b/drivers/base/regmap/regmap.c
@@ -1873,7 +1873,7 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 	/* If that didn't work fall back on linearising by hand. */
 	if (ret == -ENOTSUPP) {
 		len = map->format.reg_bytes + map->format.pad_bytes + val_len;
-		buf = kzalloc(len, GFP_KERNEL);
+		buf = kzalloc(len, map->alloc_flags);
 		if (!buf)
 			return -ENOMEM;
 
@@ -2478,7 +2478,7 @@ static int _regmap_raw_multi_reg_write(struct regmap *map,
 	if (!len)
 		return -EINVAL;
 
-	buf = kzalloc(len, GFP_KERNEL);
+	buf = kzalloc(len, map->alloc_flags);
 	if (!buf)
 		return -ENOMEM;
 
@@ -2669,7 +2669,8 @@ static int _regmap_multi_reg_write(struct regmap *map,
 		if (range || regs[i].delay_us) {
 			struct reg_sequence *base;
 
-			base = kmemdup_array(regs, num_regs, sizeof(*regs), GFP_KERNEL);
+			base = kmemdup_array(regs, num_regs, sizeof(*regs),
+					     map->alloc_flags);
 			if (!base)
 				return -ENOMEM;
 			ret = _regmap_range_multi_paged_reg_write(map, base,

-- 
2.55.0

