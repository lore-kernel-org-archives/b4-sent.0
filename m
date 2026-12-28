From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:47:29 -0600
Subject: [PATCH 1/3] mtd: parsers: qcom: Check the length of the partition
 table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mtd-qcomsmem-80-v1-1-2c7aaee8ff16@gmail.com>
References: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
In-Reply-To: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Manivannan Sadhasivam <mani@kernel.org>, linux-mtd@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472848; l=3391;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=SJiSWHeuy5AxMkOZiPwzb4hHRlKcYdsdCpi3XuhK2Ig=;
 b=+eb0XWOwbOtcoSsymLDxqF4B2SwiVDvn2AQHO4aEVJ9K0U2ALrfG/BDJ84IaLfzT/b2FqbNn6
 F4lVQUt5NTZBRfRH0szaUF6TrATa65bM9N1bmiLPmzPSPqVQtaQIrv7
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The parser reads as many entries as the header of the table announces,
but never checks that the SMEM item is that long. qcom_smem_get() does
not take a length: it returns the size of the item, which overwrites the
length calculated from the table version. That size is then ignored.

The first call has already returned the whole item and its size. Use that
size to check the header and the entries, and drop the calculation and
the second call.

Fixes: 803eb124e1a6 ("mtd: parsers: Add Qcom SMEM parser")
Cc: stable@vger.kernel.org
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/mtd/parsers/qcomsmempart.c | 32 ++++++++++++--------------------
 1 file changed, 12 insertions(+), 20 deletions(-)

diff --git a/drivers/mtd/parsers/qcomsmempart.c b/drivers/mtd/parsers/qcomsmempart.c
index 5856d2c91..6d4461707 100644
--- a/drivers/mtd/parsers/qcomsmempart.c
+++ b/drivers/mtd/parsers/qcomsmempart.c
@@ -17,9 +17,7 @@
 
 #define SMEM_FLASH_PART_MAGIC1		0x55ee73aa
 #define SMEM_FLASH_PART_MAGIC2		0xe35ebddb
-#define SMEM_FLASH_PTABLE_V3		3
 #define SMEM_FLASH_PTABLE_V4		4
-#define SMEM_FLASH_PTABLE_MAX_PARTS_V3	16
 #define SMEM_FLASH_PTABLE_MAX_PARTS_V4	48
 #define SMEM_FLASH_PTABLE_HDR_LEN	(4 * sizeof(u32))
 #define SMEM_FLASH_PTABLE_NAME_SIZE	16
@@ -58,7 +56,7 @@ static int parse_qcomsmem_part(struct mtd_info *mtd,
 			       const struct mtd_partition **pparts,
 			       struct mtd_part_parser_data *data)
 {
-	size_t len = SMEM_FLASH_PTABLE_HDR_LEN;
+	size_t len;
 	int ret, i, j, tmpparts, numparts = 0;
 	struct smem_flash_pentry *pentry;
 	struct smem_flash_ptable *ptable;
@@ -80,6 +78,11 @@ static int parse_qcomsmem_part(struct mtd_info *mtd,
 		return PTR_ERR(ptable);
 	}
 
+	if (len < SMEM_FLASH_PTABLE_HDR_LEN) {
+		pr_err("Partition table header is truncated\n");
+		return -EINVAL;
+	}
+
 	/* Verify ptable magic */
 	if (le32_to_cpu(ptable->magic1) != SMEM_FLASH_PART_MAGIC1 ||
 	    le32_to_cpu(ptable->magic2) != SMEM_FLASH_PART_MAGIC2) {
@@ -94,27 +97,16 @@ static int parse_qcomsmem_part(struct mtd_info *mtd,
 		return -EINVAL;
 	}
 
-	/* Find out length of partition data based on table version */
-	if (le32_to_cpu(ptable->version) <= SMEM_FLASH_PTABLE_V3) {
-		len = SMEM_FLASH_PTABLE_HDR_LEN + SMEM_FLASH_PTABLE_MAX_PARTS_V3 *
-			sizeof(struct smem_flash_pentry);
-	} else if (le32_to_cpu(ptable->version) == SMEM_FLASH_PTABLE_V4) {
-		len = SMEM_FLASH_PTABLE_HDR_LEN + SMEM_FLASH_PTABLE_MAX_PARTS_V4 *
-			sizeof(struct smem_flash_pentry);
-	} else {
+	if (le32_to_cpu(ptable->version) > SMEM_FLASH_PTABLE_V4) {
 		pr_err("Unknown ptable version (%d)", le32_to_cpu(ptable->version));
 		return -EINVAL;
 	}
 
-	/*
-	 * Now that the partition table header has been parsed, verified
-	 * and the length of the partition table calculated, read the
-	 * complete partition table
-	 */
-	ptable = qcom_smem_get(SMEM_APPS, SMEM_AARM_PARTITION_TABLE, &len);
-	if (IS_ERR(ptable)) {
-		pr_err("Error reading partition table\n");
-		return PTR_ERR(ptable);
+	/* The boot loader sizes the item: make sure that it holds all entries */
+	if (len < SMEM_FLASH_PTABLE_HDR_LEN +
+		  tmpparts * sizeof(struct smem_flash_pentry)) {
+		pr_err("Partition table is truncated\n");
+		return -EINVAL;
 	}
 
 	for (i = 0; i < tmpparts; i++) {

-- 
2.43.0

