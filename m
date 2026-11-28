From: TAKANO Mitsuhiro <takano32@gmail.com>
Date: Sat, 28 Nov 2026 22:21:04 +0000
Subject: [PATCH] accel/habanalabs: check for NULL block_device before
 dereferencing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-hldio-null-bdev-v1-1-ee65516c9f1f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAM9TC2sC/yXMTQqDMBBA4avIrDuQCeJPr1K6SMyoIyGWpJGCe
 HdTXX6L93ZIHIUTPKsdIm+SZA0F9KhgmE2YGMUVg1a6IdId2hpn72TFkL1H63jDtjfKWGrrURG
 U8BN5lN81fb1vp2wXHr7/ExzHCRoypWx2AAAA
X-Change-ID: 20261128-b4-hldio-null-bdev-79a0ab174f01
To: Konstantin Sinyuk <ksinyuk@kernel.org>, 
 Koby Elbaz <elbaz.koby@gmail.com>, Oded Gabbay <ogabbay@kernel.org>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 TAKANO Mitsuhiro <takano32@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795904463; l=2315;
 i=takano32@gmail.com; s=20261128; h=from:subject:message-id;
 bh=IiD7+NHKYLFqU+911O4K7zquFYR81ciRO1thDk2evXo=;
 b=+ODoMgSLxR/lEJihjAF8K2pQdJv1NkLcuYJ4aPjxGYrOKobZEbcKX512mDn5fRJsd4j8aMbGr
 9CGvu/2TiH1ALM1A6+4g/iz2rRPISo/q1Bfpq6Hkj+cpjzX9ZmEdLFD
X-Developer-Key: i=takano32@gmail.com; a=ed25519;
 pk=TRagOzwhUH617+mf3t6zOBDec87yxkHafrF76srBcI8=
X-Endpoint-Received: by B4 Relay for takano32@gmail.com/20261128 with auth_id=1682
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In hl_dio_fd_register(), bd->bd_disk is dereferenced right after reading
sb->s_bdev, before bd is checked for NULL. If the file descriptor refers
to a file on a non-block-backed filesystem (such as tmpfs or NFS),
sb->s_bdev is NULL and dereferencing bd->bd_disk triggers a NULL pointer
dereference.

Check bd before dereferencing bd->bd_disk.

Fixes: 8cbacc9a2703 ("accel/habanalabs: add NVMe Direct I/O (HLDIO) infrastructure")
Signed-off-by: TAKANO Mitsuhiro <takano32@gmail.com>
---
Verification: compile-tested on x86_64 with CONFIG_DRM_ACCEL_HABANALABS=m
and CONFIG_HL_HLDIO=y (make W=1 drivers/accel/habanalabs/common/hldio.o;
0 warnings) and checked with scripts/checkpatch.pl --strict. Checked
against linux-next (next-20261127) and lore.kernel.org for duplicates.
Not runtime-tested on Habanalabs hardware.

The change and the changelog text were produced with an AI coding
assistant (Gemini) working from the tree; I reviewed the diff and the
reasoning, and I am responsible for the submission.
---
 drivers/accel/habanalabs/common/hldio.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/accel/habanalabs/common/hldio.c b/drivers/accel/habanalabs/common/hldio.c
index c33c817a9..aa3b38be9 100644
--- a/drivers/accel/habanalabs/common/hldio.c
+++ b/drivers/accel/habanalabs/common/hldio.c
@@ -94,8 +94,6 @@ static int hl_dio_fd_register(struct hl_ctx *ctx, int fd, struct hl_dio_fd *f)
 
 	inode = file_inode(f->filp);
 	sb = inode->i_sb;
-	bd = sb->s_bdev;
-	gd = bd->bd_disk;
 
 	if (inode->i_blocks << sb->s_blocksize_bits < i_size_read(inode)) {
 		dev_err(hdev->dev, "sparse files are not currently supported\n");
@@ -103,11 +101,13 @@ static int hl_dio_fd_register(struct hl_ctx *ctx, int fd, struct hl_dio_fd *f)
 		goto fput;
 	}
 
-	if (!bd || !gd) {
+	bd = sb->s_bdev;
+	if (!bd || !bd->bd_disk) {
 		dev_err(hdev->dev, "invalid block device\n");
 		rc = -ENODEV;
 		goto fput;
 	}
+	gd = bd->bd_disk;
 	/* Get the underlying device from the block device */
 	disk_dev = disk_to_dev(gd);
 	if (!dma_pci_p2pdma_supported(disk_dev)) {

---
base-commit: f93eb7cfc4bfa5d46340f360873726e3e77f2365
change-id: 20261128-b4-hldio-null-bdev-79a0ab174f01

Best regards,
--  
TAKANO Mitsuhiro <takano32@gmail.com>

