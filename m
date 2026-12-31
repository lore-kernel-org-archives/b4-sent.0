From: Zeng Wenzheng <zengwenzheng@ncti-gba.cn>
Date: Thu, 31 Dec 2026 18:11:42 +0800
Subject: [PATCH] null_blk: Reject out-of-range sectors when setting zone
 conditions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-nullblk-zone-range-v1-1-685bd66e80ac@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAF0qNmsC/yWMQQ6CMBBFr0Jm7SS0hEK8inHR1kFGazEdMEbC3
 Wlx+X7+eysIJSaBc7VCog8LTzGDOlXgRxvvhHzLDLrWRulGYVxCcOGJvykSpuPRd60xXtVNN/S
 QxXeigb9H9HL9syzuQX4upfJwVghdtv1YppflCNu2A80OCveNAAAA
X-Change-ID: 20261231-nullblk-zone-range-87566c1037f8
To: axboe@kernel.dk, linux-block@vger.kernel.org
Cc: shinichiro.kawasaki@wdc.com, dlemoal@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798711903; l=1758;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=akBctQx2rPqZhBcjOcvJqXy0mMqBLI1uNaZMdNLdBPI=;
 b=wj2/dOjJD4k7uHoA0bJULSpXaapQQR0HFiXwKu4ZJMpk9g8XBHGGeiI+jL8AXSkZKW+X+f24I
 6seml919qP4BF3K4nvIo5yTNPrt8h37k463hvhaoksXNRqmhMZYL+mz
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing 6144 to zone_offline on a 3 MiB device with 2 MiB zones
takes the last zone offline even though the last sector is 6143.
The same problem affects zone_readonly.

zone_cond_store() checks only the zone number. When the last zone
is shorter than the zone size, sectors beyond the end of the device
can still map to that zone.

Check the sector against the device capacity as well, so that these
writes return -EINVAL without changing the zone condition.

Developed with assistance from OpenAI Codex.

Fixes: d3a5738849e0 ("null_blk: support read-only and offline zone conditions")
Signed-off-by: Zeng Wenzheng <zengwenzheng@ncti-gba.cn>
---
Tested in x86_64 and arm64 QEMU guests with 2 MiB zones. On a 3 MiB
device, writes of 6144 and 8191 to zone_readonly and zone_offline
now fail with EINVAL. BLKREPORTZONE confirmed that the zone condition
and write pointer stayed unchanged. Sector 6143 still worked, as did
sector 8191 on a 4 MiB device.
---
 drivers/block/null_blk/zoned.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/block/null_blk/zoned.c b/drivers/block/null_blk/zoned.c
index 28689f15a01a..39856951141a 100644
--- a/drivers/block/null_blk/zoned.c
+++ b/drivers/block/null_blk/zoned.c
@@ -837,7 +837,7 @@ ssize_t zone_cond_store(struct nullb_device *dev, const char *page,
 		return ret;
 
 	zone_no = null_zone_no(dev, sector);
-	if (zone_no >= dev->nr_zones) {
+	if (zone_no >= dev->nr_zones || sector >= mb_to_sects(dev->size)) {
 		pr_err("Sector out of range\n");
 		return -EINVAL;
 	}

---
base-commit: 062843af5ed098ee4487524c0646c9d0257354f6
change-id: 20261231-nullblk-zone-range-87566c1037f8

Best regards,
--  
Zeng Wenzheng <zengwenzheng@ncti-gba.cn>

