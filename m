From: Ardit Dulemata <a.dulemata@endian.com>
Date: Tue, 29 Dec 2026 10:58:19 +0100
Subject: [PATCH] io_uring/sqpoll: fix unused SQPOLL thread spinning on
 32-bit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-sqpoll-32bit-spin-v1-1-b84c0852c5f4@endian.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxA0atI1gaaiIJepbhQJ9YUGacTWwTx7
 o52+Rb/72ASVQyabIcoPzVdfALlGQxT51+C6pKBH1wRc432Ccs8Y8G9rmhBPRJRJ+zGypUlpC5
 EGXW7n8/2b/v2bxnWawTHcQIRIZbzdQAAAA==
X-Change-ID: 20261229-sqpoll-32bit-spin-111ae2df6d55
To: Jens Axboe <axboe@kernel.dk>
Cc: Pavel Begunkov <asml.silence@gmail.com>, io-uring@vger.kernel.org, 
 regressions@lists.linux.dev, stable@vger.kernel.org, 
 Ardit Dulemata <a.dulemata@endian.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798538310; l=2851;
 i=a.dulemata@endian.com; s=20261229; h=from:subject:message-id;
 bh=6IjkvDe33j4CRpYDZcBwoYrzJgYl6YmQaOvqhuR8q/4=;
 b=RBNRLlvmYpGDv97C6KQkWcWxXswT95Zrmi2yzsN01UF4A8EsjI/8vcUiG3kDL0+H3Rh0ah+OT
 7aimdFHRFWOCBu0jpl5dN1TTaQpZOwJiqrG8+Vq/Q87FzHC7OsutaIE
X-Developer-Key: i=a.dulemata@endian.com; a=ed25519;
 pk=4iHuIIZA5p/nOXAozNIc6mjZwVRwjMCLWIXMfo8oS+Y=
X-Endpoint-Received: by B4 Relay for a.dulemata@endian.com/20261229 with auth_id=2036
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On 32-bit, an SQPOLL thread created in the first five minutes after boot
uses 100% of a CPU until those five minutes are over, unless it gets work.

io_sq_thread() starts with timeout = 0 and only sleeps once jiffies is
past it. On 32-bit, jiffies starts 300 seconds before it wraps to 0, so
0 is still in the future. The same happens again to threads created after
2^31 ticks (248 days at HZ=100).

Start with the current time instead, so that a new thread without work
can sleep right away, as it already does on 64-bit. Adding sq_thread_idle
would only make it spin for that time first, with nothing to do.

This is a regression. Commit 7d41e8543d80 ("io_uring: remove indirect ctx
into sqo injection") removed the code that set the timeout for a new ctx:
v5.11 is good, v5.12 is bad. In 6.6.y it shows since 6.6.164, which has
the backport of commit af5d68f8892f ("io_uring/sqpoll: manage task_work
privately"). Before that, unrelated task_work from the scheduler happened
to end the loop.

Found by our kernel regression test framework, which compares devices
before and after a kernel update, here from 6.6.108 to 6.6.166. On small
x86 boards running a 32-bit kernel (AMD GX-210UA, 2 cores, 2 GB RAM,
HZ=100), four idle SQPOLL threads kept both cores busy for the first five
minutes after every boot. With this change they use no CPU time (confirmed
multiple times).

Then reproduced in a 32-bit x86 VM on v7.4, with a program that only sets
up an SQPOLL ring: the thread used 298 s of CPU time, and 0 s with this
change (three boots each).

NOTICE : I used AI to help with the patch.

Fixes: 7d41e8543d80 ("io_uring: remove indirect ctx into sqo injection")
Fixes: af5d68f8892f ("io_uring/sqpoll: manage task_work privately")
Cc: stable@vger.kernel.org
Signed-off-by: Ardit Dulemata <a.dulemata@endian.com>
---
To reproduce, run this as root on 32-bit within five minutes of boot and
look at the CPU time of the iou-sqp thread in "top -H":

	struct io_uring_params p = {
		.flags = IORING_SETUP_SQPOLL,
		.sq_thread_idle = 100,
	};

	syscall(__NR_io_uring_setup, 8, &p);
	pause();

6.18.y and older need a small context change, I can send backports.
---
 io_uring/sqpoll.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/io_uring/sqpoll.c b/io_uring/sqpoll.c
index 4e31474121..8a3a6c5dc0 100644
--- a/io_uring/sqpoll.c
+++ b/io_uring/sqpoll.c
@@ -304,7 +304,7 @@ static int io_sq_thread(void *data)
 {
 	struct io_sq_data *sqd = data;
 	struct io_ring_ctx *ctx;
-	unsigned long timeout = 0;
+	unsigned long timeout = jiffies;
 	char buf[TASK_COMM_LEN] = {};
 	DEFINE_WAIT(wait);
 

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261229-sqpoll-32bit-spin-111ae2df6d55

Best regards,
--  
Ardit Dulemata <a.dulemata@endian.com>

