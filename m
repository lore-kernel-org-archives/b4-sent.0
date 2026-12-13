From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:02:48 +0530
Subject: [PATCH] pmdomain: mediatek: mtk-mfg: Fix the size of the nvmem
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mfg-nvmem-v1-1-9d0f6072312f@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAMBTG8VfRuXZqG5O8ilwYB0dttCEl7264/
 NX3/S8I5JkCVMkFng4OvLgImSbQTa0bCbmPBiVUIZXMsH3naIcR3WHJopFaCy1MKfoc4mv1NPD
 5Fevmd9jNTN32ZuC+H53BtVFzAAAA
X-Change-ID: 20261213-aries-mfg-nvmem-b155050b80d4
To: Ulf Hansson <ulfh@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Nicolas Frattaroli <nicolas.frattaroli@collabora.com>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150767; l=1605;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=yTFVyAgwDqf1IiMSwgKACLt8KvhMYXQJDOHnSIqc+38=;
 b=h+r1s1/8nyg8DY5+DFuE2eQ3Jfvtyr/RrTnqcyh8cT8XSs5/QVqtF0tyo29AzNQxUlrTG5Sct
 3EVn+hvMjeHCHYmnbsEdGV9THZ4S8rbsMv9ZK0iRt6G92CHI9eByc0a
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The nvmem device is registered with a size of 4 bytes, but its only cell,
the shader present mask, is at offset 0xd8 of the shared memory. The
nvmem core then refuses to read the cell with -ERANGE.

Make the nvmem device cover the shared memory, as its read callback
already expects.

Fixes: aeb6d7c676f9 ("pmdomain: mediatek: mtk-mfg: Expose shader_present as nvmem cell")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
The shader-present nvmem cell is at offset 0xd8 of a 4 byte nvmem device,
so panthor's read of it fails with -ERANGE.

Found while adding the MT6983 (Dimensity 9000) GPU of the OnePlus Pad.

I used an LLM-based coding assistant to help write and split this patch.
I reviewed every change and tested it on the OnePlus Pad.
---
 drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c b/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c
index a52e71b3912a..e6e4be81016c 100644
--- a/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c
+++ b/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c
@@ -888,7 +888,7 @@ static int mtk_mfg_init_nvmem_provider(struct mtk_mfg *mfg)
 	config.dev = dev;
 	config.read_only = true;
 	config.priv = mfg;
-	config.size = 4;
+	config.size = mfg->shared_mem_size;
 	config.word_size = 4;
 
 	nvdev = devm_nvmem_register(dev, &config);

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-mfg-nvmem-b155050b80d4

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

