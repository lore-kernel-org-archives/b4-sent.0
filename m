From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:51:48 +0200
Subject: [PATCH] jfs: validate iag agstart in diAllocBit()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-30-v1-1-c41e78c099dc@akamai.com>
X-B4-Tracking: v=1; b=H4sIAOOsM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdYwNdQ6NkQxMDcwPTJCNDJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAE2qsdRoAAAA
X-Change-ID: 20261228-p-30-12c140705b21
To: Dave Kleikamp <shaggy@kernel.org>
Cc: jfs-discussion@lists.sourceforge.net, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548707; l=2631;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=S346tca568prT/txpU/WnrGCyfywgGuDtyAZj7gcTN4=;
 b=uxIbnzqk/5wOgnw3O25Fo7HlZB485wLnT6T6v7hZKkAMfjzL3+o5ge7kqj2g6Y4PrjFtNdrFg
 rIFtAHzqwoIBvCqCdp+BGD5RdFMu/NESdOs72TRGH0ZtryPBdabH9ui
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

diAllocBit() derives the allocation group number from the on-disk
iag->agstart and uses it without a range check to update
imap->im_agctl[agno]. im_agctl[] has MAXAG entries, so a crafted image
whose AG free inode list (or the parent's IAG on the hint path) points
to an IAG with an out-of-range agstart turns inode creation into an
out-of-bounds write relative to the kmalloc'ed struct inomap.

diNewExt() and diRead() already have this check. Compute and validate
agno at the top of diAllocBit(), before touching the IAG or the AG
control structures, and fail the allocation with -EIO if it is out of
range.

Found with an AI-assisted code review.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN/UBSAN kernel in QEMU with the crafted image; not tested on real hardware.
---
 fs/jfs/jfs_imap.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/fs/jfs/jfs_imap.c b/fs/jfs/jfs_imap.c
index b84ba4d7dfb4..fab5a6f8c4e3 100644
--- a/fs/jfs/jfs_imap.c
+++ b/fs/jfs/jfs_imap.c
@@ -2013,6 +2013,15 @@ static int diAllocBit(struct inomap * imap, struct iag * iagp, int ino)
 	struct iag *aiagp = NULL, *biagp = NULL;
 	u32 mask;
 
+	/* get the ag number of the iag and make sure it is valid, as it
+	 * is used below to index the in-memory ag control array.
+	 */
+	agno = BLKTOAG(le64_to_cpu(iagp->agstart), JFS_SBI(imap->im_ipimap->i_sb));
+	if (agno < 0 || agno >= MAXAG) {
+		jfs_error(imap->im_ipimap->i_sb, "invalid iag agstart\n");
+		return -EIO;
+	}
+
 	/* check if this is the last free inode within the iag.
 	 * if so, it will have to be removed from the ag free
 	 * inode list, so get the iags preceding and following
@@ -2040,10 +2049,8 @@ static int diAllocBit(struct inomap * imap, struct iag * iagp, int ino)
 		}
 	}
 
-	/* get the ag number, extent number, inode number within
-	 * the extent.
+	/* get the extent number, inode number within the extent.
 	 */
-	agno = BLKTOAG(le64_to_cpu(iagp->agstart), JFS_SBI(imap->im_ipimap->i_sb));
 	extno = ino >> L2INOSPEREXT;
 	bitno = ino & (INOSPEREXT - 1);
 

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-30-12c140705b21

Best regards,
--  
Shahak Morag <smorag@akamai.com>

