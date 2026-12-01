MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-ktls-recwait-v2-1-12d374acc0ae@certik.com>
X-B4-Tracking: v=1; b=H4sIAAVyDmsC/yWMSw7CMAwFr1J5jSUSBFG5CmLhJIYaqgTF4SNVv
 TsJLGf03iygXIQVjsMChV+iklMDuxkgTJSujBIbg93agzHW4b3OioXDm6QiOed24z6YSCO0y6P
 wRT6/3AkSVzj/pT79jUPtoT7zpIy+UApTV8op1pxn7B7W9Qth0mYylQAAAA==
X-Change-ID: 20261127-ktls-recwait-a777395c1da9
From: Dickson Wu <dickson.wu@certik.com>
Date: Tue, 01 Dec 2026 20:37:45 +0000
Subject: [PATCH net v2] tls: avoid recursion in tls_rx_rec_wait()
In-Reply-To: <20261127-ktls-recwait-v1-1-81155599e61e@certik.com>
References: <20261127-ktls-recwait-v1-1-81155599e61e@certik.com>
To: netdev@vger.kernel.org
Cc: John Fastabend <john.fastabend@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Sabrina Dubroca <sd@queasysnail.net>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, security@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796108805; l=3681;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=W1dw1HRURDLpJqoyRghdOrlHgY23pLvFQfccEvB6uJY=;
 b=1rOYFjuaKj9AK8iAE3cFWpKXr0NL0Uzz7m+I61I2KDpTFzaWeGivZALqVUIN8H0GsHXPD1fxP
 /kv6Qvo1y1LDLsnnnIn9ZxG2h/fRHpYKOIbd/q88bgBCWNRfYf/vpB0
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a ready record disappears from the TCP receive queue while the
socket lock is released, tls_strp_msg_load() returns false and
tls_rx_rec_wait() retries by calling itself.

The wait-queue helpers receive a pointer to a wait entry on this
function's stack. The compiler cannot tell whether they still have
that pointer after the entry is removed, so it keeps the stack frame
when the function calls itself again. GCC 14.2.0 and 15.3.0 and Clang
19.1.7 and 20.1.8 all emit a call on x86_64 defconfig with CONFIG_TLS=y,
both with and without KASAN. Each retry adds 128 to 288 bytes to the
kernel stack.

A local user can keep draining the queue with TCP_ZEROCOPY_RECEIVE while
a reader waits and overflow the kernel stack. With CONFIG_VMAP_STACK
that hits the guard page and panics.

Go back to the top of the function instead, as suggested when the
retry was added, resetting released and ret to what the recursive call
used.

Suggested-by: Paolo Abeni <pabeni@redhat.com>
Link: https://lore.kernel.org/netdev/b3a83032-8ed4-4d5d-9df9-6dbd02acac1c@redhat.com/
Fixes: 6db015fc4b5d ("tls: handle data disappearing from under the TLS ULP")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v2:
- Order the local declarations from longest to shortest.
- Explain why the compiler keeps the wait entry's stack frame.
- Report GCC 14/15 and Clang 19/20 results with and without KASAN.

Tested under x86_64 UML (VMAP_STACK, 16 KiB stack, PANIC_ON_OOPS) with a
small UML-only change so the guard page hit gets reported, networking
code otherwise stock:

- Stock and with the patch reverted: an unprivileged process (uid
  1000, also tried as uid 65534 in its own user and net namespace)
  draining a waiting kTLS reader with TCP_ZEROCOPY_RECEIVE hit the
  stack guard page within 50 retry cycles under KASAN, and within 100
  cycles on a non-KASAN GCC build.
- Patched: the same driver completed 5000 drains, up to 743 in a row
  inside a single recvmsg() call, with no panic.
- Blocking, non-blocking, MSG_WAITALL, MSG_PEEK, a 4 MiB transfer and
  EOF on close behave the same on stock and patched.
- W=1 build of net/tls/ is clean.

The tls module has to be built in or already loaded, since an
unprivileged TCP_ULP setsockopt won't autoload it. A reproducer is
available if it helps.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis and the patch
before signing off.

 net/tls/tls_sw.c | 13 ++++++++-----
 1 file changed, 8 insertions(+), 5 deletions(-)

diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index 226e0f1..17d39d5 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -1101,12 +1101,13 @@ unlock:
 static int
 tls_rx_rec_wait(struct sock *sk, bool nonblock, bool released, bool has_copied)
 {
-	struct tls_context *tls_ctx = tls_get_ctx(sk);
-	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_ctx);
+	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_get_ctx(sk));
 	DEFINE_WAIT_FUNC(wait, woken_wake_function);
-	int ret = 0;
 	long timeo;
+	int ret;
 
+retry:
+	ret = 0;
 	/* a rekey is pending, let userspace deal with it */
 	if (unlikely(ctx->key_update_pending))
 		return -EKEYEXPIRED;
@@ -1167,8 +1168,10 @@ tls_rx_rec_wait(struct sock *sk, bool nonblock, bool released, bool has_copied)
 			return sock_intr_errno(timeo);
 	}
 
-	if (unlikely(!tls_strp_msg_load(&ctx->strp, released)))
-		return tls_rx_rec_wait(sk, nonblock, false, has_copied);
+	if (unlikely(!tls_strp_msg_load(&ctx->strp, released))) {
+		released = false;
+		goto retry;
+	}
 
 	return 1;
 }
-- 
2.43.0

