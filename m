MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-jammy-2026-43067-v1-1-32fa65b295c0@certik.com>
References: <20261211-jammy-2026-43067-v1-0-32fa65b295c0@certik.com>
In-Reply-To: <20261211-jammy-2026-43067-v1-0-32fa65b295c0@certik.com>
From: Dickson Wu <dickson.wu@certik.com>
Date: Thu, 26 Mar 2026 00:58:34 -0400
Subject: [SRU][Jammy][PATCH 1/1] ext4: handle wraparound when searching for
 blocks for indirect mapped blocks
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797027346; l=3012;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=88UWmzqNmOWdiAw7IMTotgIO6zzLb8PFMdCOM20iYHw=;
 b=C4Fwkn+WJfTYdCuwqevgk2IwoFaKhVrUc8JKTorOjRKj81qIlzr45f3mUaCdvsmHgATXkwuHo
 SM97HyJ0ffKCtQt8ZIDfg32+nf1QfGIqFsWjEMg1uWvh60LBZeC8o+/
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Theodore Ts'o <tytso@mit.edu>

Commit 4865c768b563 ("ext4: always allocate blocks only from groups
inode can use") restricts what blocks will be allocated for indirect
block based files to block numbers that fit within 32-bit block
numbers.

However, when using a review bot running on the latest Gemini LLM to
check this commit when backporting into an LTS based kernel, it raised
this concern:

   If ac->ac_g_ex.fe_group is >= ngroups (for instance, if the goal
   group was populated via stream allocation from s_mb_last_groups),
   then start will be >= ngroups.

   Does this allow allocating blocks beyond the 32-bit limit for
   indirect block mapped files? The commit message mentions that
   ext4_mb_scan_groups_linear() takes care to not select unsupported
   groups. However, its loop uses group = *start, and the very first
   iteration will call ext4_mb_scan_group() with this unsupported
   group because next_linear_group() is only called at the end of the
   iteration.

After reviewing the code paths involved and considering the LLM
review, I determined that this can happen when there is a file system
where some files/directories are extent-mapped and others are
indirect-block mapped.  To address this, add a safety clamp in
ext4_mb_scan_groups().

Fixes: 4865c768b563 ("ext4: always allocate blocks only from groups inode can use")
Cc: Jan Kara <jack@suse.cz>
Reviewed-by: Baokun Li <libaokun@linux.alibaba.com>
Reviewed-by: Jan Kara <jack@suse.cz>
Signed-off-by: Theodore Ts'o <tytso@mit.edu>
Link: https://patch.msgid.link/20260326045834.1175822-1-tytso@mit.edu
Signed-off-by: Theodore Ts'o <tytso@mit.edu>
Cc: stable@kernel.org

(backported from commit bb81702370fad22c06ca12b6e1648754dbc37e0f)
[dickson: Jammy keeps the group scan inline and uses group as its starting index.]

CVE-2026-43067
Signed-off-by: Dickson Wu <dickson.wu@certik.com>

---
Jammy keeps the group scan inline and uses group as its starting index.

Tested on 29d6deffc4ca6f73143cae15da680259895be0d6:
Both kernels built fs/ext4/mballoc.o with W=1 and matching diagnostics,
built bzImage and booted under KVM. Both passed ext4_inode_test. A
separate guest run mounted an ext4 filesystem without extents or
64-bit blocks, wrote and synced a file, remounted read-only and
verified the file. The high-group wraparound case was outside runtime
coverage.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 fs/ext4/mballoc.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index 82a9121826ea..f6f9959f3e75 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -2777,6 +2777,8 @@
 		 * from the goal value specified
 		 */
 		group = ac->ac_g_ex.fe_group;
+		if (group >= ngroups)
+			group = 0;
 		ac->ac_last_optimal_group = group;
 		ac->ac_groups_linear_remaining = sbi->s_mb_max_linear_groups;
 		prefetch_grp = group;
