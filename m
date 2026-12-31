From: Xuan Zhang <zhangxuan@manus.ai>
Date: Thu, 31 Dec 2026 04:26:16 +0000
Subject: [PATCH] fs: bound the reverse bitmap scan in close_range()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-close-range-scan-v1-1-39163867e84f@manus.ai>
X-B4-Tracking: v=1; b=H4sIAGfZNWsC/yXM3QpAQBCG4VvRHNuyq/zdihzYMRhpaQcpuXeLw
 6ev771AyDMJVNEFng4WXlyAjiPAsXUDKe6CwSQm0ybVCudFSPlvEmydsj1iXtosKUwJ4bZ66vn
 8knXzW3Y7EW5vB+77AUPK/sV0AAAA
X-Change-ID: 20261231-close-range-scan-bfcc79b60829
To: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>
Cc: Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798691179; l=3864;
 i=zhangxuan@manus.ai; s=linuxoss20261231; h=from:subject:message-id;
 bh=RyLQr4///YiW5V1WjKS21E+a4ov1ehlRbpJrfSc1IjU=;
 b=IbduvsvmzVG0I0Fg/xofY4yr9vAKfVhS/YrcZjtasXvihPt6MENtE+s9BRd2aamPP+Sd18QWh
 aNqDidBqMpRA7qgmIaitAWcAHFtMtCQ9r+6T2BP49ZxMhMTgxGMWtcr
X-Developer-Key: i=zhangxuan@manus.ai; a=ed25519;
 pk=d4Gy1pcMpRwOI4KxEYAy9D9AZ6mbJ9NZn+/M7GTjZIU=
X-Endpoint-Received: by B4 Relay for zhangxuan@manus.ai/linuxoss20261231 with auth_id=2058
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

last_fd_to_close() walks open_fds backwards as far as word lo. When
it finds an empty word i, however, it passes all i preceding words
to find_last_bit(). On a sparse fdtable, closing a range that covers
just the last word can thus scan the entire bitmap while holding
files->file_lock.

Search only words [lo, i) and stop immediately if i == lo. Add lo
back to the word index derived from the relative bit number before
resuming the walk. The existing mask still filters out bits below
range->from in the first word. For FD_RANGE_EXCEPT, lo remains zero
since descriptors below the kept range may need to be closed.

On x86-64 KVM with a 1,048,576-slot fdtable and only fds 0-2 open,
close_range(1048512, 1048575, 0) went from 7396 to 77 ns in one
code layout and from 3794 to 77 ns in another. Each comparison kept
_find_last_bit() at the same address. In both layouts the time for
close_range(3, UINT_MAX, 0) changed by less than 0.2%.

Manus (AI) helped identify the scan, write the patch and benchmarks,
run the tests and draft this changelog.

Signed-off-by: Xuan Zhang <zhangxuan@manus.ai>
---
Leaving one fd open immediately below the range makes the old code
almost as fast as the new code: the backward search stops at that fd
instead of scanning down to fd 2.

To reproduce the empty case, start with only fds 0-2 open and set
RLIMIT_NOFILE to 1048576. Grow the table with these two calls:

    dup3(1, 1048575, O_CLOEXEC);
    close(1048575);

Then time close_range(1048512, 1048575, 0) in a loop. The table
stays large even though the range is empty.

Median ns/iteration on one Xeon Platinum 8252C, x86-64 KVM:

                                  layout 16          layout 32
                               before    after    before    after
  Empty range                  7396.2     76.7    3793.6     76.7
  Same, fd 1048511 kept open     78.9     76.7      79.0     76.7
  dup3() + close one fd        7533.4    191.4    3920.3    191.4
  close_range(3, UINT_MAX, 0)  7412.2   7409.1    3799.6   3803.9

The third row includes dup3(1, 1048543, O_CLOEXEC) before each call
on the same high range. The last row starts in bitmap word zero, so
there are no earlier words to skip.

Moving _find_last_bit() alone nearly halved the full-range time.
The two layouts place its entry at offsets 16 and 32 modulo 64.
Within each pair, its address and code are identical. The padding
used for this comparison is not part of the patch. Each number is
the median of eight boot medians, with 11 batches per boot.

Each of the four builds passed 22/22 close_range_test cases and
480/480 fd state checks. A separate posix_spawn() test with a closefrom
file action showed no consistent end-to-end improvement.
---
 fs/file.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/fs/file.c b/fs/file.c
index d1ff832e4..3539cee77 100644
--- a/fs/file.c
+++ b/fs/file.c
@@ -869,12 +869,16 @@ static inline unsigned int last_fd_to_close(struct fdtable *fdt, unsigned int n,
 		unsigned long set = fdt->open_fds[i];
 
 		if (!set) {
-			/* Skip the empty stretch at find_last_bit() speed. */
-			unsigned int last = find_last_bit(fdt->open_fds, i * BITS_PER_LONG);
+			unsigned int nbits = (i - lo) * BITS_PER_LONG;
+			unsigned int last;
 
-			if (last >= i * BITS_PER_LONG)
+			/* Only words [lo, i) can still contain a match. */
+			if (!nbits)
 				break;
-			i = last / BITS_PER_LONG + 1;
+			last = find_last_bit(fdt->open_fds + lo, nbits);
+			if (last >= nbits)
+				break;
+			i = lo + last / BITS_PER_LONG + 1;
 			continue;
 		}
 		/* Hop below the kept window in one step. */

---
base-commit: 19ccdec18fd37b0d8444f1eccf231f2e344450a2
change-id: 20261231-close-range-scan-bfcc79b60829

Best regards,
--  
Xuan Zhang <zhangxuan@manus.ai>

