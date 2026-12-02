From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Date: Wed, 02 Dec 2026 01:00:50 -0800
Subject: [PATCH] btrfs: skip the subvol_sem write lock for a no-op
 subvolume flags change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-btrfs-setflags-noop-read-lock-v1-1-9e2152af7219@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqDMBBG4avIrDvQWFuqVyku0uSPHSqJzIgI4
 t0bunnwbd5BBhUYDc1Bik1MSq5wl4bCx+cJLLGa2mv7cDX8XjUZG9Y0+8k4l7KwwkeeS/gyAtw
 TfdfF253qY1Ek2f//13ieP30duvZvAAAA
X-Change-ID: 20261202-btrfs-setflags-noop-read-lock-ece18e944d35
To: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>
Cc: linux-btrfs@vger.kernel.org, Boris Burkov <boris@bur.io>, 
 Leo Matrins <loemra.dev@gmail.com>, 
 Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796202055; l=2624;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=lx5Q5sCS1clhSUCa2+ZrrX38yHQr/Yz5/LGixnXNMZk=;
 b=RtKf/hsEVF71sraQUZiLjNaTCBHFkt34FW+uo5nWUnudAhsxGwWCQTuHhZft2gxgwRWvN64d5
 8Et079PWq5iCKP5Q/9ExbnNqSE9lZLKVAasqKAaW+vKtJYnuaFvaf+b
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

BTRFS_IOC_SUBVOL_SETFLAGS takes fs_info->subvol_sem for write and only then
checks whether the requested read-only state differs from the current one.
Subvolume and snapshot creation hold subvol_sem for read for the whole
operation, which includes flushing delalloc of the snapshot source and
committing a transaction.  So a request that changes nothing, such as
clearing the read-only flag of a subvolume that is already writable, has to
wait for every snapshot creation in progress.  While it waits, new readers
queue behind it, so new subvolume and snapshot creations are blocked too.

Tools that make sure a subvolume is writable before they use it issue such
no-op requests routinely, and on hosts that create snapshots all the time
they stall for the duration of a transaction commit.

Check the flag with subvol_sem held for read first, the same way
BTRFS_IOC_SUBVOL_GETFLAGS reads it, and return early if there is nothing to
do.  Otherwise take subvol_sem for write as before.  A read lock can't be
upgraded and the flag may change in between, so keep the existing check
under the write lock.  The early return comes after all the existing
permission and argument checks, so no-op requests fail with the same errors
as before.

Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
 fs/btrfs/ioctl.c | 15 ++++++++++++++-
 1 file changed, 14 insertions(+), 1 deletion(-)

diff --git a/fs/btrfs/ioctl.c b/fs/btrfs/ioctl.c
index 3de41987b5f5..25f791f8fd93 100644
--- a/fs/btrfs/ioctl.c
+++ b/fs/btrfs/ioctl.c
@@ -1376,9 +1376,22 @@ static noinline int btrfs_ioctl_subvol_setflags(struct file *file,
 		goto out_drop_write;
 	}
 
+	/*
+	 * Subvolume and snapshot creation hold subvol_sem for read for the
+	 * whole operation, including a transaction commit.  Check for a no-op
+	 * under the read lock first so that such requests neither wait for
+	 * creation to finish nor block new creations behind a queued writer.
+	 */
+	down_read(&fs_info->subvol_sem);
+	if (!!(flags & BTRFS_SUBVOL_RDONLY) == btrfs_root_readonly(root)) {
+		up_read(&fs_info->subvol_sem);
+		goto out_drop_write;
+	}
+	up_read(&fs_info->subvol_sem);
+
 	down_write(&fs_info->subvol_sem);
 
-	/* nothing to do */
+	/* The flag may have changed while subvol_sem was not held, recheck. */
 	if (!!(flags & BTRFS_SUBVOL_RDONLY) == btrfs_root_readonly(root))
 		goto out_drop_sem;
 

---
base-commit: 14bf1d1d36414abf5f7f5b8e69a1810617c5f22f
change-id: 20261202-btrfs-setflags-noop-read-lock-ece18e944d35

Best regards,
-- 
Karthick Kumaran <karthickkumaran.asv@gmail.com>

