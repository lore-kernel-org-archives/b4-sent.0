From: Peder Bergan <peder.bergan@gmail.com>
Date: Thu, 31 Dec 2026 15:56:33 +0100
Subject: [PATCH] pipe: skip preallocation for large nonblocking writes to a
 full pipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-perf-pipe-skip-full-prefill-v1-1-ff9e46c5d465@gmail.com>
X-B4-Tracking: v=1; b=H4sIACBtNmsC/yWMywrCMBBFf6XM2sEkxQf+irhI0okdLXHIWBFK/
 92kri7ncDkLKBUmhUu3QKEPK79yBbvrII4+3wl5qAzOuKN1vUWhklBYCPXJgmmeJpRCieseiIx
 xJp7taYBa2Px3q19vf9Y5PCi+W7I9glfCUHyOY1Mtbvt9s7CuP3EmlyudAAAA
X-Change-ID: 20261231-perf-pipe-skip-full-prefill-5ee0020c817d
To: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>
Cc: Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728996; l=1874;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=y8za2x7MwYLr4k5wHNgJBWK9iE3rEbRGp279zdoPjQ8=;
 b=4qCUPQk4CRlOo8WILKPRx2iuFUYuY3u7mn38pxPfLpRyD3L01kQAvxug+si0SuSWfmvjK4KYU
 NYjx/L8OykxApjPeXKhlQA+q/Zv4sPj0BBg6B+gNY8ZU1oCHVNeskMn
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With two pages cached, retrying an eight-page nonblocking write
to a full pipe can allocate and discard six pages.

For nonblocking writes larger than the retained pool, recheck
fullness under the mutex. If the pipe is full, skip preallocation
but allow a merge into the last buffer. If a reader made room,
drop the mutex to refill the pool.

I retried 32 KiB writes to a full 64 KiB pipe with an idle reader.
Median paired time per EAGAIN fell by 75% across 14 pairs of
single-vCPU x86-64 KVM boots with 4 KiB pages. On two vCPUs with
a writer retrying continuously and a reader pausing every eight
reads, median successful read latency rose by 1.7% across 12 pairs.
Transfer time changed by less than 1%.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 fs/pipe.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/fs/pipe.c b/fs/pipe.c
index 12b1e618169aa1..77e9caa7740a19 100644
--- a/fs/pipe.c
+++ b/fs/pipe.c
@@ -501,8 +501,17 @@ anon_pipe_write(struct kiocb *iocb, struct iov_iter *from)
 	if (unlikely(total_len == 0))
 		return 0;
 
+	/* Skip pages we'd trim on exit. A full ring still allows merging. */
+	if (total_len > PIPE_PREALLOC_KEEP * PAGE_SIZE &&
+	    ((READ_ONCE(filp->f_flags) & O_NONBLOCK) ||
+	     (iocb->ki_flags & IOCB_NOWAIT)) && !pipe_writable(pipe)) {
+		mutex_lock(&pipe->mutex);
+		if (pipe_is_full(pipe))
+			goto locked;
+		mutex_unlock(&pipe->mutex);
+	}
 	anon_pipe_prefill_and_lock(pipe, total_len);
-
+locked:
 	if (!pipe->readers) {
 		if ((iocb->ki_flags & IOCB_NOSIGNAL) == 0)
 			send_sig(SIGPIPE, current, 0);

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-perf-pipe-skip-full-prefill-5ee0020c817d

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

