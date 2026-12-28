From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:47:31 -0600
Subject: [PATCH 3/3] mtd: parsers: qcom: Accept up to 80 partitions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mtd-qcomsmem-80-v1-3-2c7aaee8ff16@gmail.com>
References: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
In-Reply-To: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Manivannan Sadhasivam <mani@kernel.org>, linux-mtd@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472848; l=1160;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=kSfDnZ2Y+RZJEHrMpy3I0gYldrcxRVAk0hIy4jxYuSE=;
 b=ns/tV+IIs9IitU8jT4a8enhQ00abXG6XtaV1fLyZ1m9jsaujYC0ZUu/PcGiqhBl8SDyasW5RO
 b2yJ7zdQlkWC/vkD7mxcdgiKFSVSxaV965UChOOeK9zWAhG88EcaUhk
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The parser refuses a version 4 table with more than 48 partitions
("Partition numbers exceed the max limit"), and the flash then has no
partitions at all. The Inseego FX4200, a router with a Qualcomm SDX72,
has 56.

Raise the limit to 80, the number that the downstream NAND driver for
this platform accepts in a version 4 table. The table is checked against
the size of the SMEM item, so the limit does not guard the memory access.

Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/mtd/parsers/qcomsmempart.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/mtd/parsers/qcomsmempart.c b/drivers/mtd/parsers/qcomsmempart.c
index 6d4461707..dbfef1771 100644
--- a/drivers/mtd/parsers/qcomsmempart.c
+++ b/drivers/mtd/parsers/qcomsmempart.c
@@ -18,7 +18,7 @@
 #define SMEM_FLASH_PART_MAGIC1		0x55ee73aa
 #define SMEM_FLASH_PART_MAGIC2		0xe35ebddb
 #define SMEM_FLASH_PTABLE_V4		4
-#define SMEM_FLASH_PTABLE_MAX_PARTS_V4	48
+#define SMEM_FLASH_PTABLE_MAX_PARTS_V4	80
 #define SMEM_FLASH_PTABLE_HDR_LEN	(4 * sizeof(u32))
 #define SMEM_FLASH_PTABLE_NAME_SIZE	16
 

-- 
2.43.0

