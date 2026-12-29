From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:52:14 +0200
Subject: [PATCH] fs/ntfs3: bound restart area copy by the size of r_page
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-13-v1-1-a3b2a573d6d3@akamai.com>
X-B4-Tracking: v=1; b=H4sIAP2sM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQ2NdMwMD47RkC8tkU7MUJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAJdv8i1oAAAA
X-Change-ID: 20261228-p-13-6003fc89c56d
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>, 
 Yin Xiujiang <yinxiujiang@kylinos.cn>
Cc: ntfs3@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548733; l=2705;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=41hpbsZBzs9LOFYcjmjIbFvPw6HNIcBunbEWPYT0L5o=;
 b=l7sBuUN1NmbhLSaewSMcqCnJAKuv30+93pITcezSqASvB0VHuBV114pVZ2W4SWNvTDmLDB70c
 kx/Z3vY7F+3ALm0me+febTEGmNVQiDJG9vhR7xyI1QQ6xpSuYf4+7E0
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

log_replay() reads the restart page into a 4K buffer (rst_info.r_page)
and then adopts the on-disk sys_page_size/page_size, which can be 64K.
is_rst_area_valid() bounds ra_off + ra_len only by the on-disk
sys_page_size, so the restart area copy (memcpy(ra, ra2, ra_size)) can
read up to ~60K past r_page when a crafted image is mounted.

Remember the size r_page was read with and reject restart areas that do
not fit in it. Real restart areas are a few hundred bytes.

Found with an AI-assisted code review.

Fixes: ecfbd57cf9c5 ("fs/ntfs3: Fix slab-out-of-bounds in r_page")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN kernel in QEMU with the reproducer;
not tested on real hardware.
---
 fs/ntfs3/fslog.c | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/fs/ntfs3/fslog.c b/fs/ntfs3/fslog.c
index da5c4523dce8..ad9ff954680c 100644
--- a/fs/ntfs3/fslog.c
+++ b/fs/ntfs3/fslog.c
@@ -4150,6 +4150,7 @@ int log_replay(struct ntfs_inode *ni, bool *initialized)
 	const struct LOG_REC_HDR *lrh;
 	bool is_mapped;
 	bool is_ro = sb_rdonly(sbi->sb);
+	u32 r_page_size;
 	u64 t64;
 	u16 t16;
 	u32 t32;
@@ -4293,6 +4294,13 @@ int log_replay(struct ntfs_inode *ni, bool *initialized)
 		goto out;
 	}
 
+	/*
+	 * rst_info.r_page was allocated and read by read_log_page() with
+	 * the page size in effect at that time, which is not necessarily
+	 * the on-disk sys_page_size adopted below.
+	 */
+	r_page_size = log->page_size;
+
 	/*
 	 * If the log page or the system page sizes have changed, we can't
 	 * use the log file. We must use the system page size instead of the
@@ -4356,6 +4364,16 @@ int log_replay(struct ntfs_inode *ni, bool *initialized)
 	log->data_size = log->page_size - log->data_off;
 	log->reserved = log->data_size - log->record_header_len;
 
+	/*
+	 * is_rst_area_valid() bounds ra_off + ra_len by the on-disk
+	 * sys_page_size only.  The restart area is copied out of r_page
+	 * below, so it must also fit in the bytes that were actually read.
+	 */
+	if (log->ra_off + log->ra_size > r_page_size) {
+		err = -EINVAL;
+		goto out;
+	}
+
 	vbo = lsn_to_vbo(log, log->last_lsn);
 
 	if (vbo < log->first_page) {

---
base-commit: 1d02cfd3728388f8a2faf25e251e4bb7ac664898
change-id: 20261228-p-13-6003fc89c56d

Best regards,
--  
Shahak Morag <smorag@akamai.com>

