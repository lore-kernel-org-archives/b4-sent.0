From: TAKANO Mitsuhiro <takano32@gmail.com>
Date: Sat, 28 Nov 2026 23:17:25 +0000
Subject: [PATCH v2] scsi: be2iscsi: fix NULL pointer dereference in
 beiscsi_alloc_mem() error path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-scsi-be2iscsi-null-mem-array-v2-1-78a10bdf86b4@gmail.com>
X-B4-Tracking: v=1; b=H4sIAARhC2sC/42OQQ6CQBAEv0L27Bhnowie/IfhsDuMMIYFswNEQ
 vi7gB/w1pV0qns2ylFYzS2ZTeRRVLp2BXtIDNWurRikXNnYk00RbQb+DEoq4NnKHtqhaSBwABe
 jm+B6IuYSy0tOuVkt78hP+ewLj+LHOvgXU79pt0Yt2ndx2i+MuPX+XxsREDJLaept7nyG9yo4a
 Y7UBVMsy/IFTSWDKeAAAAA=
X-Change-ID: 20261128-b4-scsi-be2iscsi-null-mem-array-70ceed1d59c9
To: Ketan Mukadam <ketan.mukadam@broadcom.com>, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 TAKANO Mitsuhiro <takano32@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795907844; l=3057;
 i=takano32@gmail.com; s=20261128; h=from:subject:message-id;
 bh=ZzPGJQjzHbMHWDARu6CofuYmgi3cNJiMSWgHHEBnW60=;
 b=/2GCPF8/VvOZQDpa0voeXfIBSaEs0dpmwbRkdE6mXqwOMebjr9atuazlZd4SFRuvdcRRq6FKH
 nEZeL0q6T48BjkM2tQNtJfJ1U8cm3ocyFgKBQE4uHZQDyWDsaoicK5y
X-Developer-Key: i=takano32@gmail.com; a=ed25519;
 pk=TRagOzwhUH617+mf3t6zOBDec87yxkHafrF76srBcI8=
X-Endpoint-Received: by B4 Relay for takano32@gmail.com/20261128 with auth_id=1682
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In beiscsi_alloc_mem(), both jumps to free_mem occur while the current
mem_descr->mem_array is still NULL and the j DMA fragments allocated for
the current descriptor are stored in mem_arr_orig[0..j-1]. The error path
dereferences mem_descr->mem_array[j - 1] directly, causing a NULL pointer
dereference whenever j > 0, and also skips freeing init_mem[0].mem_array
when unwinding earlier descriptors.

Free the j fragments from mem_arr_orig first, then unwind and free all
previously completed descriptors from i - 1 down to 0.

Fixes: 6733b39a1301 ("[SCSI] be2iscsi: add 10Gbps iSCSI - BladeEngine 2 driver")
Signed-off-by: TAKANO Mitsuhiro <takano32@gmail.com>
---
Verification: compile-tested on x86_64 with CONFIG_BE2ISCSI=m
(make W=1 drivers/scsi/be2iscsi/be_main.o; 0 warnings) and checked with
scripts/checkpatch.pl --strict. Checked against linux-next (next-20261127)
and lore.kernel.org for duplicates. Not runtime-tested on OneConnect
hardware.

The change and the changelog text were produced with an AI coding
assistant (Gemini) working from the tree; I reviewed the diff and the
reasoning, and I am responsible for the submission.
---
Changes in v2:
- Add Fixes tag pointing to the initial be2iscsi driver commit.
- EDITME: use bulletpoints and terse descriptions.
- Link to v1: https://patch.msgid.link/20261128-b4-scsi-be2iscsi-null-mem-array-v1-1-82c66b29ab81@gmail.com
---
 drivers/scsi/be2iscsi/be_main.c | 28 ++++++++++++++--------------
 1 file changed, 14 insertions(+), 14 deletions(-)

diff --git a/drivers/scsi/be2iscsi/be_main.c b/drivers/scsi/be2iscsi/be_main.c
index cadcaefaa..b420715ea 100644
--- a/drivers/scsi/be2iscsi/be_main.c
+++ b/drivers/scsi/be2iscsi/be_main.c
@@ -2555,22 +2555,22 @@ static int beiscsi_alloc_mem(struct beiscsi_hba *phba)
 	kfree(mem_arr_orig);
 	return 0;
 free_mem:
-	mem_descr->num_elements = j;
-	while ((i) || (j)) {
+	for (; j > 0; j--) {
+		mem_arr = &mem_arr_orig[j - 1];
+		dma_free_coherent(&phba->pcidev->dev, mem_arr->size,
+				  mem_arr->virtual_address,
+				  (unsigned long)mem_arr->bus_address.u.a64.address);
+	}
+	while (i > 0) {
+		i--;
+		mem_descr--;
 		for (j = mem_descr->num_elements; j > 0; j--) {
-			dma_free_coherent(&phba->pcidev->dev,
-					    mem_descr->mem_array[j - 1].size,
-					    mem_descr->mem_array[j - 1].
-					    virtual_address,
-					    (unsigned long)mem_descr->
-					    mem_array[j - 1].
-					    bus_address.u.a64.address);
-		}
-		if (i) {
-			i--;
-			kfree(mem_descr->mem_array);
-			mem_descr--;
+			mem_arr = &mem_descr->mem_array[j - 1];
+			dma_free_coherent(&phba->pcidev->dev, mem_arr->size,
+					  mem_arr->virtual_address,
+					  (unsigned long)mem_arr->bus_address.u.a64.address);
 		}
+		kfree(mem_descr->mem_array);
 	}
 	kfree(mem_arr_orig);
 	kfree(phba->init_mem);

---
base-commit: f93eb7cfc4bfa5d46340f360873726e3e77f2365
change-id: 20261128-b4-scsi-be2iscsi-null-mem-array-70ceed1d59c9

Best regards,
--  
TAKANO Mitsuhiro <takano32@gmail.com>

