From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:46:45 +0200
Subject: [PATCH v2] xfs: fix 32-bit wraparound in the buffer log item
 bitmap bounds check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-28-v2-1-7368ad61f313@akamai.com>
X-B4-Tracking: v=1; b=H4sIAFQZNWsC/zWNzQ6CMBAGX4Xs2Zp2tSKcfA/DoZRFVsNPWmw0h
 He3hXjZZJL5Zhfw5Jg8lNkCjgJ7HocIeMjAdmZ4kOAmMqDEi0K8iknEo1FjY/OT1LmBqE6OWv5
 smXu1s3/XT7Jz2iajYz+P7rv9CSp5/2SxJ4MSStDZoiwK29Za3szL9IaPduyhWtf1B6wvlmOrA
 AAA
X-Change-ID: 20261228-p-28-5252dc73057a
To: Carlos Maiolino <cem@kernel.org>, "Darrick J. Wong" <djwong@kernel.org>, 
 Ibrahim Hashimov <security@auditcode.ai>, Brian Foster <bfoster@redhat.com>
Cc: linux-xfs@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642004; l=4049;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=TeHuOmpgs3p3dlTZoayUGLfJSMc6nifxKfuivFqzEFQ=;
 b=iYgwcD00jiMbpM3R/TpawX0XWFrqCWG3yvP0g3haIdLPnerqSJOVoOFvwqaJvVm0D5YpmUy7u
 xu2ER76+EglA4g/gCnYA27mIAQEJR++yIdyMc5nAspq5vup3lMpR1Du
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xlog_recover_do_reg_buffer() rejects a logged dirty region that does
not fit in the recovered buffer, but computes the end of the region
as ((uint)bit << XFS_BLF_SHIFT) + (nbits << XFS_BLF_SHIFT) in 32 bits.
bit and nbits come from the on-disk bitmap, whose size is only
limited by the length of the first log region, and that region can
be grown far beyond the size of any valid bitmap with continued op
headers.

A bitmap of 2^20 words with only bit 0x1FFFFFF set makes the sum wrap
to 0, the check passes, and memcpy() writes the logged data to
b_addr + 0xFFFFFF80, about 4 GiB past the buffer, at mount time.

Do the bounds computation in 64 bits, and reject buffers that are to be
replayed with a bitmap larger than XFS_BLF_DATAMAP_SIZE words. No kernel
writes that for them.

Cancelled buffers are exempt, because their bitmap is never used. Before
commit e8db2aafcedb ("xfs: fix memory corruption during remote attr value
buffer invalidation") in v5.6, up to 32 words were logged for cancelled
remote attribute values on filesystems with blocks larger than 4k.
Compute the end of the bitmap without indexing blf_data_map[], so that
UBSAN does not warn about them.

Found with an AI-assisted code review. The fix and this message were
written with AI assistance.

Fixes: 813f8136a2ce ("xfs: bounds-check buffer log item's dirty bitmap")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Tested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM) with crafted
logs. The oversized bitmap from the description crashes the kernel
without the patch and is refused with it. A log with a cancelled 128 KiB
buffer and a bitmap of 32 words is recovered with v2, as without the
patch. v1 refused to mount it. Not run through fstests.
A reproducer is available to the maintainers on request.

Please take this instead of v1.

Changes in v2:
- allow larger bitmaps for cancelled buffers, which kernels before v5.6
  could write
- avoid the UBSAN warning for them
- Link to v1: https://patch.msgid.link/20261229-p-28-v1-1-e4c2099cfb50@akamai.com
---
 fs/xfs/xfs_buf_item.c         | 13 ++++++++++++-
 fs/xfs/xfs_buf_item_recover.c |  3 +--
 2 files changed, 13 insertions(+), 3 deletions(-)

diff --git a/fs/xfs/xfs_buf_item.c b/fs/xfs/xfs_buf_item.c
index 1a4ef34af8d5..b0b4c44592a2 100644
--- a/fs/xfs/xfs_buf_item.c
+++ b/fs/xfs/xfs_buf_item.c
@@ -99,8 +99,19 @@ xfs_buf_log_check_iovec(
 	if (offsetof(struct xfs_buf_log_format, blf_data_map) > iovec->iov_len)
 		return false;
 
+	/*
+	 * A buffer that gets replayed never needs more than
+	 * XFS_BLF_DATAMAP_SIZE words.  Remote attr value buffers that were
+	 * cancelled by kernels before v5.6 can have more, but the bitmap of a
+	 * cancelled buffer is never used.
+	 */
+	if (!(blfp->blf_flags & XFS_BLF_CANCEL) &&
+	    blfp->blf_map_size > XFS_BLF_DATAMAP_SIZE)
+		return false;
+
 	item_end = (char *)iovec->iov_base + iovec->iov_len;
-	bmp_end = (char *)&blfp->blf_data_map[blfp->blf_map_size];
+	bmp_end = (char *)blfp->blf_data_map +
+			blfp->blf_map_size * sizeof(blfp->blf_data_map[0]);
 	return bmp_end <= item_end;
 }
 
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

