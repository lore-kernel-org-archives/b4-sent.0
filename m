From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:53:45 +0200
Subject: [PATCH] fs/ntfs3: validate dirty page entry size in log replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-15-v1-1-50729319c3f4@akamai.com>
X-B4-Tracking: v=1; b=H4sIAFitM2sC/yXMQQ5AMBCF4avIrDXpjBRxFbFAB2OBtIikcXfF8
 kv+9wJ4dsIeqiSA41O8rEsEpgn0U7uMrMRGA2nKkahUm0KjtMkICzbWEkJMN8eDXN9N3fz2Rzd
 zv79buO8HroaAIWgAAAA=
X-Change-ID: 20261228-p-15-053217e5dd21
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: ntfs3@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548824; l=2768;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=OxbUbtffJ7PEAfbdnWUUdK5c/p6Xgto61yDC8E4qfrE=;
 b=UmWo7O3UEmEF25Gf1kdt6AfvunJxCDSnLk45g4vnwNqweN1RIuxE4A2qw8alys61AWl6G+A2O
 rNFLAjOyFkjCb+wqoXb+DCKa0n0ydyttG0mQ099TIz25rPVp4jHEHrJ
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_dp_table() accepts a dirty page table whose entry size is smaller
than sizeof(struct DIR_PAGE_ENTRY). log_replay() then computes a wrapped
lcns_follow and writes the entry header and page_lcns[] past the end of
the table when a crafted image is mounted.

alloc_rsttbl_from_idx() also follows the on-disk free list without
checking for its end, so it can walk off the table.

Require the dirty page entry size to cover a DIR_PAGE_ENTRY, and stop
alloc_rsttbl_from_idx() at the end of the free list.

Found with an AI-assisted code review.

Fixes: b46acd6a6a62 ("fs/ntfs3: Add NTFS journal")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
---
 fs/ntfs3/fslog.c | 22 ++++++++++++++++++++++
 1 file changed, 22 insertions(+)

diff --git a/fs/ntfs3/fslog.c b/fs/ntfs3/fslog.c
index da5c4523dce8..8a87ba892158 100644
--- a/fs/ntfs3/fslog.c
+++ b/fs/ntfs3/fslog.c
@@ -916,6 +916,16 @@ static bool check_dp_table(const struct RESTART_TABLE *dptbl)
 	u32 rsize = le16_to_cpu(dptbl->size);
 	struct DIR_PAGE_ENTRY *dp = NULL;
 
+	/*
+	 * log_replay() creates new entries in this table and fills the
+	 * fixed DIR_PAGE_ENTRY header, deriving lcns_follow from
+	 * (rsize - sizeof(struct DIR_PAGE_ENTRY)) / sizeof(u64).  A smaller
+	 * entry size makes that wrap and the header overrun the entry,
+	 * even when no entry is allocated yet.
+	 */
+	if (rsize < sizeof(struct DIR_PAGE_ENTRY))
+		return false;
+
 	while ((dp = enum_rstbl((struct RESTART_TABLE *)dptbl, dp))) {
 		if (struct_size(dp, page_lcns, le32_to_cpu(dp->lcns_follow)) >
 		    rsize)
@@ -1094,6 +1104,9 @@ static inline void *alloc_rsttbl_from_idx(struct RESTART_TABLE **tbl, u32 vbo)
 	 * interested and the previous entry.
 	 */
 	off = le32_to_cpu(rt->first_free);
+	if (!off)
+		return NULL;
+
 	e = Add2Ptr(rt, off);
 
 	if (off == vbo) {
@@ -1115,6 +1128,15 @@ static inline void *alloc_rsttbl_from_idx(struct RESTART_TABLE **tbl, u32 vbo)
 
 		/* Lookup up the next entry the list. */
 		off = le32_to_cpu(*last_e);
+
+		/*
+		 * The on-disk table may hold free entries that are not on
+		 * the free list.  Do not walk past the end of the list or
+		 * outside of the table.
+		 */
+		if (!off || off > bytes_per_rt(rt) - esize)
+			return NULL;
+
 		e = Add2Ptr(rt, off);
 
 		/* If this is our match we are done. */

---
base-commit: 1d02cfd3728388f8a2faf25e251e4bb7ac664898
change-id: 20261228-p-15-053217e5dd21

Best regards,
--  
Shahak Morag <smorag@akamai.com>

