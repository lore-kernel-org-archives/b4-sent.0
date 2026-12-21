From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 11:22:18 +0100
Subject: [PATCH] fs/file: skip trailing empty slots in dup_fd()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-submit-dup-fd-tail-v1-1-b58867e95c96@gmail.com>
X-B4-Tracking: v=1; b=H4sIANn9KGsC/yWMywrCMBBFf6XM2sEmQkr9FXGRx8SOmBiStAil/
 26iy3O55+xQKDMVuA47ZNq48Ds2EKcB7KLjg5BdY5CjVEJKgWU1gSu6NaF3WDW/kLScx0lNFzU
 LaGLK5Pnzi97uf27Wk2ztpf4wuhCarKNd+tTxvPmCIWCi7OE4vgZXzDOZAAAA
X-Change-ID: 20261221-submit-dup-fd-tail-ea2907673691
To: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>
Cc: Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848542; l=3424;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=0mW5VYpTalMYUj6oFr/c3mK72fSrBQH9tfY7RLNp6/E=;
 b=xnYGy3CreS9i4oyrvlJ4PdBFeUoEQiBBPbArZp/+nVvHkvSv5UQ9Hf4t7nR3f5Adc+fzFFuEO
 scL3ujn4tzfAyhnpPo+luUFa2mY35q91ey5h6WJAz29ipwBU0kH1pN2
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With only descriptors 0 through 2 open, dup_fd() visits 64 slots on
a 64-bit machine. It holds file_lock while clearing 61 bits that are
already clear and storing NULL in the corresponding slots.

For an unfiltered copy, stop the pointer loop after the last set bit
in open_fds. This still includes reserved slots where fd_install()
has yet to publish the file. Round up only for the bitmap copy and
let the existing memset after unlocking clear the remaining pointers.

Keep the word-aligned limit when close_range() drops descriptors
so the loop clears their bits in the last copied word.

I timed unshare(CLONE_FILES) in children sharing the parent's file
table, with descriptors 0 through N-1 open. The table shows median
ns per call over 24 pairs of boots on a Ryzen 7 9800X3D with one
pinned KVM vCPU. I alternated the boot order between pairs.

     N     before     after
     3        241       131
    32        300       247
    64        380       373
    65        554       434

The saving disappears within the noise at a full word and returns
when the next word has just one bit set.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
The parent had previously opened and closed fd 1024. I timed only
the unshare syscall in each child and took the median of five batches
of 800 calls per boot. A Bash pipeline showed no clear gain. Neither
did fork/exec when I toggled the change at boot in the same image.

The close_range and unshare selftests passed. I also checked a fork
while a blocked FIFO open held the last slot of a bitmap word.
---
 fs/file.c | 11 ++++++-----
 1 file changed, 6 insertions(+), 5 deletions(-)

diff --git a/fs/file.c b/fs/file.c
index fd08d34874ac68..ebdd0e89c58459 100644
--- a/fs/file.c
+++ b/fs/file.c
@@ -381,8 +381,9 @@ static unsigned long dup_fd_dropped_word(struct fdtable *fdt, unsigned int i,
 }
 
 /*
- * Note that a sane fdtable size always has to be a multiple of
- * BITS_PER_LONG, since we have bitmaps that are sized by this.
+ * Only the bitmap copy needs a whole number of words. For an ordinary
+ * fork, stop copying pointers immediately after the last open bit.
+ * With a range, process the entire last word to clear dropped bits.
  *
  * range is optional. When close_range() is asked to unshare dup_fd()
  * will leave any files behind according to the range and its flags. The
@@ -394,10 +395,10 @@ static unsigned int sane_fdtable_size(struct fdtable *fdt, struct fd_range *rang
 	unsigned int last = find_last_bit(fdt->open_fds, fdt->max_fds);
 	unsigned int i;
 
+	if (!range)
+		return last == fdt->max_fds ? 0 : last + 1;
 	if (last == fdt->max_fds)
 		return NR_OPEN_DEFAULT;
-	if (!range)
-		return ALIGN(last + 1, BITS_PER_LONG);
 
 	if (range->flags & FD_RANGE_CLOEXEC_ONLY) {
 		/* The close-on-exec bits decide what is dropped, walk the words. */
@@ -488,7 +489,7 @@ struct files_struct *dup_fd(struct files_struct *oldf, struct fd_range *range)
 		open_files = sane_fdtable_size(old_fdt, range);
 	}
 
-	copy_fd_bitmaps(new_fdt, old_fdt, open_files / BITS_PER_LONG);
+	copy_fd_bitmaps(new_fdt, old_fdt, BITS_TO_LONGS(open_files));
 
 	old_fds = old_fdt->fd;
 	new_fds = new_fdt->fd;

---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261221-submit-dup-fd-tail-ea2907673691

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

