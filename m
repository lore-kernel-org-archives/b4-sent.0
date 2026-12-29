From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:51:20 +0200
Subject: [PATCH] xfs: fix 32-bit wraparound in the buffer log item bitmap
 bounds check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-28-v1-1-e4c2099cfb50@akamai.com>
X-B4-Tracking: v=1; b=H4sIAMesM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdIGFqZGqUkmxubGBqnqgEVFpQlJqWWQE2JjoWwi8uTcpKTS4
 B6VWqrQUAlZt2amgAAAA=
X-Change-ID: 20261228-p-28-5252dc73057a
To: Carlos Maiolino <cem@kernel.org>, "Darrick J. Wong" <djwong@kernel.org>, 
 Ibrahim Hashimov <security@auditcode.ai>, Brian Foster <bfoster@redhat.com>
Cc: linux-xfs@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548679; l=2845;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=dQJDKEp5hYr6Jf4qLwB1hMdsGX22ASMycQrMR4rVv7I=;
 b=7POZfBQ+DadbHFe5wwbh/dWXzy7g/4EeW5SMZva1tG6Z3WP1S6WTFPEYHXYxqN7Ru1vlwxcP1
 AHAlMAjsrWtCkBrEyNQpya30bfb8I+3AEQaryE/hspO4U2ZEYEVs6Ev
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xlog_recover_do_reg_buffer() rejects a logged dirty region that does
not fit in the recovered buffer, but computes the end of the region
as ((uint)bit << XFS_BLF_SHIFT) + (nbits << XFS_BLF_SHIFT) in 32 bits.
bit and nbits come from the on-disk bitmap, whose size is only
limited by the length of the first log region, and that region can
be grown without bound with continued op headers.

A bitmap of 2^20 words with only bit 0x1FFFFFF set makes the sum wrap
to 0, the check passes, and memcpy() writes the logged data to
b_addr + 0xFFFFFF80, about 4 GiB past the buffer, at mount time.

Do the bounds computation in 64 bits, and reject buffer log formats
whose bitmap is larger than XFS_BLF_DATAMAP_SIZE words, which no
kernel ever writes.

Found with an AI-assisted code review.

Fixes: 813f8136a2ce ("xfs: bounds-check buffer log item's dirty bitmap")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN/UBSAN kernel in QEMU with the crafted image; not tested with xfstests or on real hardware.
---
 fs/xfs/xfs_buf_item.c         | 4 ++++
 fs/xfs/xfs_buf_item_recover.c | 3 +--
 2 files changed, 5 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_buf_item.c b/fs/xfs/xfs_buf_item.c
index 1a4ef34af8d5..646e5a3fbc74 100644
--- a/fs/xfs/xfs_buf_item.c
+++ b/fs/xfs/xfs_buf_item.c
@@ -99,6 +99,10 @@ xfs_buf_log_check_iovec(
 	if (offsetof(struct xfs_buf_log_format, blf_data_map) > iovec->iov_len)
 		return false;
 
+	/* A buffer log item never needs more than XFS_BLF_DATAMAP_SIZE words. */
+	if (blfp->blf_map_size > XFS_BLF_DATAMAP_SIZE)
+		return false;
+
 	item_end = (char *)iovec->iov_base + iovec->iov_len;
 	bmp_end = (char *)&blfp->blf_data_map[blfp->blf_map_size];
 	return bmp_end <= item_end;
diff --git a/fs/xfs/xfs_buf_item_recover.c b/fs/xfs/xfs_buf_item_recover.c
index 57929f115055..f4575062c319 100644
--- a/fs/xfs/xfs_buf_item_recover.c
+++ b/fs/xfs/xfs_buf_item_recover.c
@@ -498,8 +498,7 @@ xlog_recover_do_reg_buffer(
 		 * than copying past the end of it.
 		 */
 		if (XFS_IS_CORRUPT(mp, BBTOB(bp->b_length) <
-				((uint)bit << XFS_BLF_SHIFT) +
-				(nbits << XFS_BLF_SHIFT))) {
+				(((u64)bit + nbits) << XFS_BLF_SHIFT))) {
 			xfs_alert(mp,
 	"Bad buffer log item dirty bitmap (bit %d, nbits %d) for %d-byte buffer at daddr 0x%llx.",
 				bit, nbits, BBTOB(bp->b_length),

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-28-5252dc73057a

Best regards,
--  
Shahak Morag <smorag@akamai.com>

