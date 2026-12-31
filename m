From: Peder Bergan <peder.bergan@gmail.com>
Date: Thu, 31 Dec 2026 16:01:02 +0100
Subject: [PATCH] nvme-pci: skip counting DMA-BUF segments when PRPs are
 certain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-perf-nvme-dmabuf-skip-sgl-count-v1-1-ffdc2fc3a6cb@gmail.com>
X-B4-Tracking: v=1; b=H4sIAC1uNmsC/yWNQQ6CMBBFr0Jm7UTaRo1exbiYlilUpTQdICaEu
 9vq8r38vL+BcA4scGs2yLwGCVMsoA4NuIFizxi6wqBbfVbaKEycPcZ1ZOxGsotHeYWE0r/RTUu
 ckS4nMtZ759srlErK7MPn93B//FkW+2Q312xdWBJGmym6oap6oMyxWtj3L7CTEuOhAAAA
X-Change-ID: 20261231-perf-nvme-dmabuf-skip-sgl-count-a75a3bffcf09
To: Keith Busch <kbusch@kernel.org>, Jens Axboe <axboe@kernel.dk>, 
 Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>
Cc: linux-nvme@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798729265; l=2074;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=rKi/UZwzrapI5TCsiLV/n3g8C9MP1smus+mlbCdRZvo=;
 b=GBQJuTRsEPKQIWQ2gA4AWUlhfdlSGNOp4uLEjN5Hz0sYBPPvAquk/K795nJusDb/T46Vl8g/0
 lKv6r+5MnpeDaMb7vofnyh7zFPxky2Wo1GXzQNk22dja1D5ceRmlbHI
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Counting DMA-BUF segments requires walking past every segment
before the request offset. The average segment size cannot exceed
the payload, even rounded up.

When SGLs are optional, use PRPs directly if the threshold is
zero or exceeds the payload. Read the threshold once.

I ran io_uring fixed reads into a fragmented 64 MiB udmabuf on
QEMU NVMe under x86-64 KVM. At the default 32 KiB threshold,
median paired time for a 4 KiB read at a buffer offset of 63 MiB
fell by 34% across ten boot pairs. At offset zero it changed by
less than 1%.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 drivers/nvme/host/pci.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/nvme/host/pci.c b/drivers/nvme/host/pci.c
index ab4ed0ac23a7fa..60a33193630354 100644
--- a/drivers/nvme/host/pci.c
+++ b/drivers/nvme/host/pci.c
@@ -1363,10 +1363,14 @@ err_free:
 static blk_status_t nvme_rq_setup_dmabuf(struct request *req,
 		struct nvme_queue *nvmeq, enum nvme_use_sgl use_sgl)
 {
+	unsigned int threshold = READ_ONCE(sgl_threshold);
 	unsigned int entries;
 	size_t avg_seg;
 
-	if (use_sgl == SGL_UNSUPPORTED)
+	/* The average segment size cannot exceed the payload size. */
+	if (use_sgl == SGL_UNSUPPORTED ||
+	    (use_sgl == SGL_SUPPORTED &&
+	     (!threshold || blk_rq_payload_bytes(req) < threshold)))
 		return nvme_rq_setup_dmabuf_map(req, nvmeq);
 
 	entries = nvme_pci_dmabuf_sgl_nents(req);
@@ -1376,7 +1380,7 @@ static blk_status_t nvme_rq_setup_dmabuf(struct request *req,
 
 	avg_seg = entries ?
 		DIV_ROUND_UP(blk_rq_payload_bytes(req), entries) : 0;
-	if (sgl_threshold && avg_seg >= sgl_threshold)
+	if (avg_seg >= threshold)
 		return nvme_rq_setup_dmabuf_sgl(req, nvmeq, entries);
 
 	return nvme_rq_setup_dmabuf_map(req, nvmeq);

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-perf-nvme-dmabuf-skip-sgl-count-a75a3bffcf09

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

