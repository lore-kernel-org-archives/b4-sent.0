From: Zijie Zhao <zzjas98@gmail.com>
Date: Thu, 03 Dec 2026 17:56:16 -0600
Subject: [PATCH] affs: reject inodes with an unknown secondary type
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-kbug-l1898-v1-1-25877f93d4a7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJ8BEmsC/yXMQQ5AMBBA0avIrDVpKyhXEQtqMAjSIpKmd1cs3
 +J/BxYNoYUycmDwIkvbGiDiCPTYrAMy6oJBcpkJyRM2t+fAFqEKxXSqOE/yTum0hxDsBnu6v1l
 V/7ZnO6E+3gN4/wD0VdhubgAAAA==
X-Change-ID: 20261203-kbug-l1898-c580037d8c5f
To: David Sterba <dsterba@suse.com>
Cc: Christian Brauner <brauner@kernel.org>, Jan Kara <jack@suse.cz>, 
 Mateusz Guzik <mjguzik@gmail.com>, linux-fsdevel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796342175; l=1557;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=aNnsn/rtP2YxD/0D5+VuGSwv6GfJlihPp5QJvt6Lu0E=;
 b=0ZMCw3Yx/SqwvM/Fjv5JlxXL86QMBRXV3jGfQRMwUu2qzAAr1BqijAkF1Yx8jAO2ezKE4VDy0
 FwX2CKUPTLUCnf4SAsTa++LrXkJNcQOPujbdNKQRWaVFI4wYtoHKHZb
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

affs_iget() only adds a file type to i_mode for the secondary types it
knows. Any other stype in a corrupted header block yields an inode
with no S_IFMT bits, which lookup instantiates and which trips the
VFS_BUG_ON_INODE() in may_open() with CONFIG_DEBUG_VFS. Fail such
inodes with -EIO, as is already done for ST_LINKFILE.

Found by a static analysis tool.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Fixes: af153bb63a33 ("vfs: catch invalid modes in may_open()")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/affs/inode.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/affs/inode.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/affs/inode.c b/fs/affs/inode.c
index c7de9c793ab8..7b390842f5b2 100644
--- a/fs/affs/inode.c
+++ b/fs/affs/inode.c
@@ -147,6 +147,10 @@ struct inode *affs_iget(struct super_block *sb, unsigned long ino)
 		inode->i_op = &affs_symlink_inode_operations;
 		inode->i_data.a_ops = &affs_symlink_aops;
 		break;
+	default:
+		affs_warning(sb, "read_inode", "unknown stype %d on inode %d",
+			     be32_to_cpu(tail->stype), block);
+		goto bad_inode;
 	}
 
 	inode_set_mtime(inode,

---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261203-kbug-l1898-c580037d8c5f

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

