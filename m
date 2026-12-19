From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sat, 19 Dec 2026 03:12:19 -0500
Subject: [PATCH net v2] net/iucv: reconcile the socket state when connect()
 severs the path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-disp-2c508754-v2-1-7895d7e943a4@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCQAwAf6XkbCANu334K+LBpmkbD2vZVBFK/
 91VjzMws4NrNnU4VztkfZnbIxXgUwWy3NKsaGNhYOKm5rrHIeBoviJLpK6NAUWEQkdKsZ+gZGv
 Wyd6/5QWSbnD9S38Od5XtO4Pj+ABiAa67eQAAAA==
X-Change-ID: 20261219-b4-disp-2c508754-ccc0480e059f
To: Jakub Kicinski <kuba@kernel.org>, 
 Alexandra Winter <wintera@linux.ibm.com>, 
 Eric Dumazet <edumazet@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, 
 "David S. Miller" <davem@davemloft.net>, 
 Hidayath Khan <hidayath@linux.ibm.com>
Cc: netdev@vger.kernel.org, Nagamani PV <nagamani@linux.ibm.com>, 
 linux-s390@vger.kernel.org, Simon Horman <horms@kernel.org>, 
 Thorsten Winkler <twinkler@linux.ibm.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797667938; l=4180;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=dU2b7mxJzHxxefPTkSlRZ/zxknLT7uD+/wyEhD6REE4=;
 b=Cx8P3z/ItrBRfzqdZ0dIFHC8GCrl5MAid4Gp7J6Jmx4ltrLIJe/NLJ9ARvPMRsCAwqhWgEo7o
 9D6GIJAccWjC6uPvrQCX0OUePQ5+v/FZEaDKfQ1qtxSeaHqJ30Z4C2j
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A connack can land between iucv_sock_wait() returning an error and the
sever at the end of iucv_sock_connect(): iucv_callback_connack() writes
IUCV_CONNECTED from the iucv tasklet with no socket lock, and
lock_sock() does not exclude it. The sever clears iucv->path and leaves
the state, so connect() fails on a socket still claiming a connection
it no longer has. A later sendmsg() or poll() reads iucv->path->msglim
through the NULL pointer in iucv_below_msglim(). The sever runs on
every failed classic connect that set up a path, O_NONBLOCK included.

Reconcile the state only if it is IUCV_CONNECTED after the sever, so
an ordinary failed connect still returns the socket to its pre-connect
state. Once the sever has returned, the iucv tasklet runs no callback
for the path: iucv_path_sever() takes it out of iucv_path_table[] under
iucv_table_lock, which iucv_tasklet_fn() holds across dispatch.

Fixes: 18becbc5479f ("af_iucv: avoid left over IUCV connections from failing connects")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
v2: commit message only. The sentence on the sever is limited to the
iucv tasklet's callbacks (AI review of v1 [1]), poll() is named, and
the sever is said to run only on a failed connect that set up a path.
v1: https://lore.kernel.org/all/20260815-b4-disp-e1faf4b7-v1-1-2a8a143a0055@proton.me/

Run on s390x under QEMU TCG (two vCPUs, -icount) with a model of the
z/VM side of IUCV and two emulated HiperSockets devices, not on z/VM
or hardware. Kernels: net at 9287b6bb221d with and without this patch,
KASAN and lockdep on; neither reported anything. For the cases below,
both carry test-only delays that open each window every time, and
test-only prints.

I made connect() fail with the connack in the window four ways, two
boots per kernel: O_NONBLOCK, a signal, SO_SNDTIMEO, and O_NONBLOCK with
the connack held in the iucv tasklet. Without the patch, each left the
socket IUCV_CONNECTED with iucv->path NULL. poll() and send() then read
msglim through NULL; here that lands in lowcore and does not fault.
shutdown(SHUT_WR) read the path id the same way and sent an IUCV SEND on
path 0. No path 0 was open, so CP answered rc 1. With the patch the
socket was IUCV_DISCONN, with no read through NULL and no SEND. With the
connack held, the sever waited for the callback, which set
IUCV_CONNECTED before the sever returned. No callback ran for the path
after that. An ordinary failed connect() ended IUCV_BOUND on both.

A SYN|ACK aimed at a bound classic socket left it IUCV_BOUND with and
without this patch, one boot each: since 80230a18c164, the lookup in
afiucv_hs_rcv() skips it. With that commit's check taken out, the same
frame made it IUCV_CONNECTED with no path. Without the test-only
changes, my 17 other tests of the z/VM transport end the same on both.

No NULL check of iucv->path is added: by inspection, a reader can still
load the path before a sever clears it and use it after the free; a
check would not stop that.

[1] https://lore.kernel.org/all/20260820193752.1074271-2-kuba@kernel.org/
---
 net/iucv/af_iucv.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/net/iucv/af_iucv.c b/net/iucv/af_iucv.c
index ce13fe3c85b5..654056c6a05c 100644
--- a/net/iucv/af_iucv.c
+++ b/net/iucv/af_iucv.c
@@ -789,8 +789,16 @@ static int iucv_sock_connect(struct socket *sock, struct sockaddr_unsized *addr,
 	if (sk->sk_state == IUCV_DISCONN || sk->sk_state == IUCV_CLOSED)
 		err = -ECONNREFUSED;
 
-	if (err && iucv->transport == AF_IUCV_TRANS_IUCV)
+	if (err && iucv->transport == AF_IUCV_TRANS_IUCV) {
 		iucv_sever_path(sk, 0);
+		/* A connack may have landed while the wait was unwinding; the
+		 * path is gone, so the socket must not still claim it.
+		 */
+		if (sk->sk_state == IUCV_CONNECTED) {
+			sk->sk_state = IUCV_DISCONN;
+			sk->sk_state_change(sk);
+		}
+	}
 
 done:
 	release_sock(sk);

---
base-commit: 9287b6bb221d039c444faf4176187fcbf09e8bf8
change-id: 20261219-b4-disp-2c508754-ccc0480e059f

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

