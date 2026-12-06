From: Bin Luo <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: oe-linux-nfc@lists.linux.dev, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH net] nfc: rawsock: serialize sock->state and dev read in
 rawsock_sendmsg()
Date: Sun, 06 Dec 2026 11:08:59 -0000
Message-ID: <20261206110859.377-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: quoted-printable
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796555339; l=2449;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=Lbqqm8X+IeH/qSHkLFyirG4DGwqjETjjZwtF4GKrEmE=;
 b=IjSyhc83n6D4jdvheqJhS7yO98uHx2SdQRV6c3Mv0UF4QRHW456t/XMHmMDEcTHM+KO1M14si
 Nwxyz5NYn/nABIz+wbmkgjmjYYuNysMk7ogLZS9lNTgbZWOsfXokgLw
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

rawsock_sendmsg() currently loads dev = nfc_rawsock(sk)->dev before
checking sock->state != SS_CONNECTED, without holding lock_sock(sk) or
using acquire/release ordering.

Meanwhile, rawsock_connect() sets nfc_rawsock(sk)->dev and transitions
sock->state to SS_CONNECTED under lock_sock(sk).  If an unprivileged
SOCK_SEQPACKET socket invokes connect() and sendmsg() concurrently on
two threads, rawsock_sendmsg() can read dev == NULL, then observe
sock->state == SS_CONNECTED and pass NULL into nfc_alloc_send_skb(),
dereferencing dev->tx_headroom and crashing the kernel.

Discovered during Sashiko AI review of a related rawsock patch series
and reproduced live in QEMU KVM on an unmodified kernel using
/dev/virtual_nci without delay injection:

  KASAN: null-ptr-deref in range [0x0000000000000590-0x0000000000000597]
  RIP: 0010:nfc_alloc_send_skb+0x35/0x1b0
  Call Trace:
   rawsock_sendmsg+0x15b/0x4d0
   __sys_sendto+0x36f/0x3c0

Acquire lock_sock(sk) around the sock->state check and dev load in
rawsock_sendmsg() (matching llcp_sock_sendmsg()), releasing the socket
lock before calling nfc_alloc_send_skb().

Verified fixed in QEMU KVM (KASAN, LOCKDEP, DEBUG_OBJECTS) across 400
concurrent connect()/sendmsg() race iterations (0 Oops, 0 warnings) and
tools/testing/selftests/nci/nci_dev (8/8 passed).

Fixes: 23b7869c0fd0 ("NFC: add the NFC socket raw protocol")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/nfc/rawsock.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/net/nfc/rawsock.c b/net/nfc/rawsock.c
index f7d7a59..61c08c6 100644
--- a/net/nfc/rawsock.c
+++ b/net/nfc/rawsock.c
@@ -216,7 +216,7 @@ static void rawsock_tx_work(struct work_struct *work)
 static int rawsock_sendmsg(struct socket *sock, struct msghdr *msg, size_t len)
 {
 	struct sock *sk = sock->sk;
-	struct nfc_dev *dev = nfc_rawsock(sk)->dev;
+	struct nfc_dev *dev;
 	struct sk_buff *skb;
 	int rc;
 
@@ -225,8 +225,13 @@ static int rawsock_sendmsg(struct socket *sock, struct msghdr *msg, size_t len)
 	if (msg->msg_namelen)
 		return -EOPNOTSUPP;
 
-	if (sock->state != SS_CONNECTED)
+	lock_sock(sk);
+	if (sock->state != SS_CONNECTED) {
+		release_sock(sk);
 		return -ENOTCONN;
+	}
+	dev = nfc_rawsock(sk)->dev;
+	release_sock(sk);
 
 	skb = nfc_alloc_send_skb(dev, sk, msg->msg_flags, len, &rc);
 	if (skb == NULL)
-- 
2.43.0


