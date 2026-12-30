From: zengwenzheng <zengwenzheng@ncti-gba.cn>
Date: Wed, 30 Dec 2026 17:41:51 +0800
Subject: [PATCH] null_blk: Reject max_sectors smaller than a page or
 logical block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-nullblk-limits-v1-1-b3a1166ed910@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAN7RNGsC/yWMQQ6CMBBFr0JmbRNokRivYlzMlEFGSzUdMCaEu
 9Pi8v3891ZQTsIK12qFxF9ReccMzakCP2J8sJE+M9jado11tYlLCBReJsgks5pz13tHl3ZwLUK
 WPokH+R3B2/3PutCT/Vwq5UGobChh9GOZJpQI27YDAs0zPIkAAAA=
X-Change-ID: 20261230-nullblk-limits-56dc3b84f34a
To: axboe@kernel.dk, linux-block@vger.kernel.org
Cc: linux-kernel@vger.kernel.org, 8209240404@csu.edu.cn, hch@lst.de
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798623715; l=2289;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=mxjXaTbCV53Sj/fNZosIQdj112CaslsR0xvA3J8Eybw=;
 b=BVWjOgQCzqefWfUNKzJjfDdNG3RFzr6pIndUIbAmQHjRKbFzD6NK69rzfX+v6gBVqWoaER/4j
 6nIqrYoz9zOBcTaeEajtf6rPe10nur5j7zpc351g/bpimW0S/McZD66
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Powering on a null_blk device with max_sectors set to 1 via configfs
triggers a warning in blk_validate_limits(). The old
blk_queue_max_hw_sectors() setter raised small limits to one page.
Since null_blk started passing queue limits to blk_mq_alloc_disk(),
the block layer sees the user-supplied value directly.

A limit large enough for a page can still be too small for a logical
block. For example, on a system with 4 KiB pages, an 8 KiB block size
and a limit of 8 sectors trigger a second warning in the same function.

Reject both cases in null_validate_conf() before allocating the disk.
Keep returning -EINVAL on activation and leave zero to select the
block layer default.

Developed with assistance from OpenAI Codex.

Fixes: e440626b1caf ("null_blk: pass queue_limits to blk_mq_alloc_disk")
Reported-by: Kong lingchen <8209240404@csu.edu.cn>
Closes: https://lore.kernel.org/r/3b84ea5e.112cc.1a2b631fd07.Coremail.8209240404@csu.edu.cn/
Signed-off-by: zengwenzheng <zengwenzheng@ncti-gba.cn>
---
I tested ten configurations before and after the change in x86_64
QEMU with 4 KiB pages and logical block sizes of 512 and 8192 bytes.
The four invalid configurations still returned -EINVAL on activation,
without the two warnings in blk_validate_limits(). The six valid
configurations retained their queue limits, including max_sectors=0.
---
 drivers/block/null_blk/main.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/block/null_blk/main.c b/drivers/block/null_blk/main.c
index d3eef8d3bc46..5d9fd0ff6337 100644
--- a/drivers/block/null_blk/main.c
+++ b/drivers/block/null_blk/main.c
@@ -1888,6 +1888,13 @@ static int null_validate_conf(struct nullb_device *dev)
 		return -EINVAL;
 	}
 
+	if (dev->max_sectors &&
+	    (dev->max_sectors < PAGE_SECTORS ||
+	     dev->max_sectors < (dev->blocksize >> SECTOR_SHIFT))) {
+		pr_err("max_sectors is too small\n");
+		return -EINVAL;
+	}
+
 	if (dev->home_node != NUMA_NO_NODE &&
 	    (dev->home_node >= nr_node_ids || !node_online(dev->home_node))) {
 		pr_err("invalid home_node value\n");

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261230-nullblk-limits-56dc3b84f34a

Best regards,
--  
zengwenzheng <zengwenzheng@ncti-gba.cn>

