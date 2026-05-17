MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-jammy-2026-64025-v1-1-21664b6d6663@certik.com>
References: <20261211-jammy-2026-64025-v1-0-21664b6d6663@certik.com>
In-Reply-To: <20261211-jammy-2026-64025-v1-0-21664b6d6663@certik.com>
From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 17 May 2026 23:56:26 +0900
Subject: [SRU][Jammy][PATCH 1/1] bpf, skmsg: fix verdict sk_data_ready
 racing with ktls rx
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797031120; l=3321;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=WIRdsCoQ53c590zJ4cLzW8BpNaEAlAIoV6Suejc7llE=;
 b=53EL/yQkueA+QEqIOFu5Ut/8PCOIyna27J2fYnmoK0NrOuv5MyJRkatFvRUd+wySgDpCuqWS+
 RfNRoy/qzb1A+Tr2gA4D8qJKnuYWyoki+ZCSwUiAmouU5Wk6cumGKPN
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Xingwang Xiang <v3rdant.xiang@gmail.com>

sk_psock_strp_data_ready() already checks tls_sw_has_ctx_rx() and
defers to psock->saved_data_ready when a TLS RX context is present,
avoiding a conflict with the TLS strparser's ownership of the receive
queue (commit e91de6afa81c, "bpf: Fix running sk_skb program types
with ktls").

sk_psock_verdict_data_ready() has no equivalent guard.  When a socket
is inserted into a sockmap (BPF_SK_SKB_VERDICT) before TLS RX is
configured, tls_sw_strparser_arm() saves sk_psock_verdict_data_ready
as rx_ctx->saved_data_ready.  On data arrival:

  tls_data_ready -> tls_strp_data_ready -> tls_rx_msg_ready
    -> saved_data_ready() = sk_psock_verdict_data_ready()
      -> tcp_read_skb() drains sk_receive_queue via __skb_unlink()
         without calling tcp_eat_skb(), so copied_seq is not advanced.

tls_strp_msg_load() then finds tcp_inq() >= full_len (stale), calls
tcp_recv_skb() on the now-empty queue, hits WARN_ON_ONCE(!first), and
returns with rx_ctx->strp.anchor.frag_list pointing at a psock-owned
(potentially freed) skb.  tls_decrypt_sg() subsequently walks that
frag_list: use-after-free.

Apply the same fix as sk_psock_strp_data_ready(): if a TLS RX context
is present, call psock->saved_data_ready (sock_def_readable) to wake
recv() waiters and return immediately, leaving the receive queue
untouched.  TLS retains sole ownership of the queue and decrypts the
record normally through tls_sw_recvmsg().

Fixes: ef5659280eb1 ("bpf, sockmap: Allow skipping sk_skb parser program")
Signed-off-by: Xingwang Xiang <v3rdant.xiang@gmail.com>
Link: https://patch.msgid.link/20260517145630.20521-2-v3rdant.xiang@gmail.com
Signed-off-by: Jakub Kicinski <kuba@kernel.org>

(backported from commit ddf8029623a1af20e984c040e89ff918158397ab)
[dickson: Jammy uses read_sock and has no post-read notification block.]

CVE-2026-64025
Signed-off-by: Dickson Wu <dickson.wu@certik.com>

---
Jammy uses read_sock and has no post-read notification block.

Tested on 29d6deffc4ca6f73143cae15da680259895be0d6:
Both kernels built net/core/skmsg.o with W=1 under Jammy generic and
allmodconfig and booted under KVM. Both passed 179 TLS selftests in a
separate TLS configuration. The sockmap runs also matched. All four
sockmap_ktls disconnect cases returned EOPNOTSUPP, and test_sockmap
passed 40 of 42 cases with the same two kTLS SOCKHASH failures. The
receive race was outside runtime coverage.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 net/core/skmsg.c |   13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/net/core/skmsg.c b/net/core/skmsg.c
index 2bf60619dc7b..a1be5d3bce1b 100644
--- a/net/core/skmsg.c
+++ b/net/core/skmsg.c
@@ -1240,9 +1240,20 @@
 
 static void sk_psock_verdict_data_ready(struct sock *sk)
 {
-	struct socket *sock = sk->sk_socket;
+	struct sk_psock *psock;
+	struct socket *sock;
 	read_descriptor_t desc;
 
+	rcu_read_lock();
+	psock = sk_psock(sk);
+	if (psock && tls_sw_has_ctx_rx(sk)) {
+		psock->saved_data_ready(sk);
+		rcu_read_unlock();
+		return;
+	}
+	rcu_read_unlock();
+
+	sock = sk->sk_socket;
 	if (unlikely(!sock || !sock->ops || !sock->ops->read_sock))
 		return;
 
