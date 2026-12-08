From: =?utf-8?q?Orkun_Emin_Sar=C4=B1?= <sariorkunemin@gmail.com>
Date: Wed, 09 Dec 2026 00:16:09 +0300
Subject: [PATCH] ext4: don't enable verity on inodes using the buffered
 iomap path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261209-ext4-verity-iomap-v1-1-63635f0b4fbd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMzQ5FMBBA4VeRWZukrUbEq4jFYDASP2l7xY14d
 8XyW5xzgmcn7KFMTnC8i5d1idBpAu1Iy8AoXTQYZXJtVIF8BIt7jMIfZZ1pQ22JepU1NusIYrc
 57uV4n1X92f+aidvwjOC6bgpuWSp1AAAA
X-Change-ID: 20261208-ext4-verity-iomap-14aaf03b43da
To: Theodore Ts'o <tytso@mit.edu>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>
Cc: Eric Biggers <ebiggers@kernel.org>, fsverity@lists.linux.dev, 
 linux-ext4@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Orkun_Emin_Sar=C4=B1?= <sariorkunemin@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796764569; l=1600;
 i=sariorkunemin@gmail.com; s=20261103; h=from:subject:message-id;
 bh=Dp75kjidrR8YldQmpCJyZPeXMUNrGu5HefBks/cWLxs=;
 b=83si7jf+ue434YP2t5jsJFWppp85MdPwLN8Wj6ebgM+D5oiUBvaHku2yYNMTC9nzFyuVhZQ3z
 9WGHSY7e0VpDwrGnITU0gsZI6tVhM3iT6ougbPheT/TBmh1Rg9i5I1S
X-Developer-Key: i=sariorkunemin@gmail.com; a=ed25519;
 pk=MJ3Y3somkGDQVAXOSR189QAqWOcfzYCRkL1cSQgJXnE=
X-Endpoint-Received: by B4 Relay for sariorkunemin@gmail.com/20261103 with auth_id=1408
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ext4_enable_buffered_iomap() skips inodes on file systems with the
verity feature, but the feature can be set later with
EXT4_IOC_SET_TUNE_SB_PARAM. Inodes already set up keep ext4_iomap_aops.
FS_IOC_ENABLE_VERITY on such an inode then writes the Merkle tree with
pagecache_write(), which calls ->write_begin. ext4_iomap_aops has none,
so the kernel calls a NULL pointer.

Reject these inodes in ext4_begin_enable_verity().

Found with AI-assisted code review (Claude Code).

Fixes: bdcbb0f19e92 ("ext4: partially enable iomap for the buffered I/O path of regular files")
Signed-off-by: Orkun Emin Sarı <sariorkunemin@gmail.com>
---
Regression in v7.4-rc1 only. Needs the buffered_iomap mount option and
CAP_SYS_ADMIN to set the verity feature at runtime. No reproducer was
run; build-tested with LLVM=1 W=1 and FS_VERITY=y.
---
 fs/ext4/verity.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/ext4/verity.c b/fs/ext4/verity.c
index 56fe3e5b33..645ff5a6a8 100644
--- a/fs/ext4/verity.c
+++ b/fs/ext4/verity.c
@@ -83,6 +83,10 @@ static int ext4_begin_enable_verity(struct file *filp)
 	if (IS_DAX(inode) || ext4_test_inode_flag(inode, EXT4_INODE_DAX))
 		return -EINVAL;
 
+	/* pagecache_write() needs ->write_begin, which ext4_iomap_aops lacks */
+	if (ext4_inode_buffered_iomap(inode))
+		return -EOPNOTSUPP;
+
 	if (ext4_verity_in_progress(inode))
 		return -EBUSY;
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261208-ext4-verity-iomap-14aaf03b43da

Best regards,
--  
Orkun Emin Sarı <sariorkunemin@gmail.com>

