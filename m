From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Thu, 03 Dec 2026 04:32:10 -0600
Subject: [PATCH] btrfs: don't inflate the search ioctl buffer size before a
 retry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-kbug-l1232-v1-1-42bd36fd45e1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAClFEWsC/yXMTQ5AMBBA4avIrDXR8RtXEQtlyiBIqyIRd1csv
 8V7F1gyTBbK4AJDB1teFw8ZBtAOzdKT4M4bMMJMYhSLSblezBJjFI1OujwtlNJZDj7YDGk+v1l
 V/7ZOjdTu7wHu+wExFP4kbgAAAA==
X-Change-ID: 20261203-kbug-l1232-af4d758bbf67
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Josef Bacik <josef@toxicpanda.com>, 
 Filipe Manana <fdmanana@suse.com>, linux-btrfs@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796293930; l=3451;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=Qhs1ThmHy4Gxh7ufyWT0JedPa0SOGpyu6SkBV89z9uI=;
 b=5pblQqiMTlOchPJl6rm73Tje1q3gn4YO4r5hku11n8g5eYs30izOzAa46mLVp+J4E9hSTbUmw
 yTSdfl6ukTLCUPh7M4gc/wEmkUnedrWnANWuW+4H2ef6g2VYo8AkCXM
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the first matching item does not fit in the user buffer,
copy_to_sk() stores the needed size in *buf_size, clears item_len, and
sets ret to -EOVERFLOW. It then copies a header with a zero length to
user space. *buf_size also holds the size of the user buffer.
copy_to_sk() uses it for its size checks, and search_ioctl() uses it
for the fault-in.

If copying that header with copy_to_user_nofault() fails, copy_to_sk()
returns 0 so search_ioctl() faults the buffer in and searches again.
But *buf_size keeps the needed size. search_ioctl() then faults in that
larger range. In the next copy_to_sk() call, the item passes the size
check and is copied in full. The ioctl writes past the buffer the
caller passed in (buf_size for BTRFS_IOC_TREE_SEARCH_V2, and the fixed
size args structure for BTRFS_IOC_TREE_SEARCH). It returns success
instead of -EOVERFLOW or the empty header. If the memory after the
buffer is not writable, it returns -EFAULT instead.

The header copy can fault after the fault-in when the page is
reclaimed, zapped, or write-protected in between. For example, another
thread can do this with madvise(MADV_DONTNEED) or fork(). Both ioctls
need CAP_SYS_ADMIN, and only the caller's own memory is written.

Store the needed size in *buf_size only when returning -EOVERFLOW,
after the header is copied. That way, a retry uses the buffer size the
caller passed in.

Found by a static analysis tool.

Fixes: a48b73eca4ce ("btrfs: fix potential deadlock in the search ioctl")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Runtime-tested on x86_64 in QEMU (defconfig plus btrfs, no KASAN) on
7bf28227ce75: a root program searches for one 8038-byte xattr item with
buf_size 4096 while a second thread calls madvise(MADV_DONTNEED) on the
buffer page, or fork(), in a loop.

Before: with either madvise or fork in the second thread, some calls
returned 0 and wrote 3974 bytes past buf_size; same for the v1 ioctl.
With the memory after the buffer unmapped, some calls failed with
EFAULT instead.
After: neither happened.

A single-threaded caller on a swapping guest did not hit it. fstests
was not run. No Cc: stable: the caller needs CAP_SYS_ADMIN and only its
own memory is written.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/btrfs/ioctl.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/btrfs/ioctl.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/fs/btrfs/ioctl.c b/fs/btrfs/ioctl.c
index 6ebb59d06b0c..67e8c5f457a3 100644
--- a/fs/btrfs/ioctl.c
+++ b/fs/btrfs/ioctl.c
@@ -1504,7 +1504,6 @@ static noinline int copy_to_sk(struct btrfs_path *path,
 			 * handle -EOVERFLOW
 			 */
 
-			*buf_size = sizeof(sh) + item_len;
 			item_len = 0;
 			ret = -EOVERFLOW;
 		}
@@ -1545,9 +1544,11 @@ static noinline int copy_to_sk(struct btrfs_path *path,
 		}
 		(*num_found)++;
 
-		/* -EOVERFLOW from above. */
-		if (ret)
+		/* -EOVERFLOW from above, report the needed buffer size. */
+		if (ret) {
+			*buf_size = sizeof(sh) + btrfs_item_size(leaf, i);
 			return ret;
+		}
 
 		if (*num_found >= sk->nr_items)
 			return 1;

---
base-commit: 7bf28227ce75263222261ca29d51e7289f313321
change-id: 20261203-kbug-l1232-af4d758bbf67

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

