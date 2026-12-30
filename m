From: Zeng Wenzheng <zengwenzheng@ncti-gba.cn>
Date: Thu, 31 Dec 2026 03:26:47 +0800
Subject: [PATCH] nvme-pci: honor sgl_threshold=0 for single-segment I/O
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-nvme-sgl-zero-v1-1-7e0792ff12a8@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAPZaNWsC/yWMQQ6CMBBFr0Jm7SS2RSRexbCY1gHGSDEdJUbC3
 Wl1+X7+eysoJ2GFS7VC4kVU5pjBHCoII8WBUW6ZwR5tY6wzGJeJUYcHfjnNeHamJWrr/tQ4yM4
 zcS+fX+/a/Vnf/s7hVSLl4UkZfaIYxjJNJBG2bQfaXAf2iAAAAA==
X-Change-ID: 20261231-nvme-sgl-zero-7318aa84f563
To: hch@lst.de, kbusch@kernel.org, linux-nvme@lists.infradead.org
Cc: cryptoninja2008@gmail.com, axboe@kernel.dk, sagi@grimberg.me
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798658809; l=2023;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=YXnxNKQWrWPpDFbbP/qzSK9+aruN160DII2Y1NqWWgw=;
 b=mXhnVNXbmWkD3SumSme+aIf8jt8SPWVzSS1ujjqLN8V3A6iWxh5HroX+mps8COJsB0Tu0CXZw
 b2BMSROQywuDx/TJxCLnBVQ/wePN381TnpViDIlsVcKZeNJXT3LtVqI
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Setting sgl_threshold to zero still allows ordinary single-segment
requests to use an SGL if the data does not fit in two PRP entries.
This prevents users from disabling SGLs on controllers that reject
such requests.

Merging the simple PRP and SGL paths dropped the check for a zero
threshold. Fall back to the DMA iterator in this case so it can
build a PRP list. Keep using an inline SGL when the request requires
one, and leave the fast path unchanged for nonzero thresholds.

Developed with assistance from OpenAI Codex.

Fixes: cd71b52a559d ("nvme-pci: merge the simple PRP and SGL setup into a common helper")
Reported-by: Crypto Ninja <cryptoninja2008@gmail.com>
Closes: https://lore.kernel.org/r/CAPf6GdHALWxFRiQVJzMYFKRfvrizdbB6tVO=E0_hL2WtYSQ9TQ@mail.gmail.com/
Signed-off-by: Zeng Wenzheng <zengwenzheng@ncti-gba.cn>
---
Tested in x86_64 and arm64 QEMU guests using direct reads from an
emulated NVMe namespace. With sgl_threshold=0, QEMU traced PRPs
instead of inline SGLs for 12 KiB and 128 KiB reads. A 128 KiB
passthrough read still used an SGL. All reads returned the expected
data. The reported Solidigm hardware was not tested.
---
 drivers/nvme/host/pci.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/nvme/host/pci.c b/drivers/nvme/host/pci.c
index ab4ed0ac23a7..6caaee4d514a 100644
--- a/drivers/nvme/host/pci.c
+++ b/drivers/nvme/host/pci.c
@@ -1438,7 +1438,8 @@ static blk_status_t nvme_pci_setup_data_simple(struct request *req,
 	bool prp_possible = prp1_offset + bv.bv_len <= NVME_CTRL_PAGE_SIZE * 2;
 	dma_addr_t dma_addr;
 
-	if (!use_sgl && !prp_possible)
+	if (!prp_possible && use_sgl != SGL_FORCED &&
+	    (use_sgl == SGL_UNSUPPORTED || !sgl_threshold))
 		return BLK_STS_AGAIN;
 	if (is_pci_p2pdma_page(bv.bv_page))
 		return BLK_STS_AGAIN;

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-nvme-sgl-zero-7318aa84f563

Best regards,
--  
Zeng Wenzheng <zengwenzheng@ncti-gba.cn>

