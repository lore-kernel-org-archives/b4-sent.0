From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Date: Fri, 01 Jan 2027 12:19:08 +0530
Subject: [PATCH net] vsock/virtio: don't wait for more data than the peer
 can send
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-gift-53-0101-121718-v1-1-3484b5297c75@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMBCE4Vchc3aT7hoEfRXjodQF10M1bTEmh
 Hen4vGbZP4FWZNpxqVZkPRj2V6xgg8NwsPHScnu1RAnnWPHNNlYqD3SDhbuuKfgRPuzDN6fFPX
 5Tjrad69eEbXg9h/zPDw1lF8P67oBpzK+v3wAAAA=
X-Change-ID: 20270101-gift-53-0101-121718-c02e892baa6e
To: Stefan Hajnoczi <stefanha@redhat.com>, 
 Stefano Garzarella <sgarzare@osdev.it>, 
 Bobby Eshleman <bobbyeshleman@meta.com>, 
 "Michael S. Tsirkin" <mst@redhat.com>, Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Xuan Zhuo <xuanzhuo@linux.alibaba.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: kvm@vger.kernel.org, virtualization@lists.linux.dev, 
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 Rahul Kumar Rai <learn.rahul.rai@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798786149; l=3065;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=jhd4S3di8y0dil6smV7DjWoiOgifhe3GEsmWvZ/tP+g=;
 b=pslgvXnipK63NbRARTsbNfcoPda71J//F9CVr8dk+04kf6QYKk4pF8PwrvQcXGvNObarNnxsa
 3Ac0/23UxtjCb1EFdu7A9LoWt5MaJ3gx7rNT9DvwsrHY+GigpNkUbMG
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 8ee784fdf006 ("vsock/virtio: cap TX credit to local buffer
size"), the sender stops at its own buffer size. If SO_RCVLOWAT of the
receiver is larger than that, both sides get stuck: the receiver waits for
data in poll(), the sender waits for credit.

Fix this by treating the socket as readable when the peer can't send more
without a credit update, as tcp_epollin_ready() does.

Reproduced on v6.18.71 and v7.4, but not on v6.18, over vsock_loopback with
a 1M buffer and SO_RCVLOWAT 512K on the receiver and the default buffer on
the sender. With this patch the receiver wakes up. vsock_test passes.

Found and written with an AI assistant (Claude Code).

Fixes: 8ee784fdf006 ("vsock/virtio: cap TX credit to local buffer size")
Cc: stable@vger.kernel.org
Signed-off-by: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
---
This is separate from the SEQPACKET regression I reported on 31 December.

I can share the reproducer, or turn it into a vsock_test case.

"vsock: wait for EOM before reporting SEQPACKET readable" touches the same
lines. I can rebase on top of it.
---
 net/vmw_vsock/virtio_transport_common.c | 22 ++++++++++++++++++++--
 1 file changed, 20 insertions(+), 2 deletions(-)

diff --git a/net/vmw_vsock/virtio_transport_common.c b/net/vmw_vsock/virtio_transport_common.c
index bd2d43ff1213..9e0aa6abc9e2 100644
--- a/net/vmw_vsock/virtio_transport_common.c
+++ b/net/vmw_vsock/virtio_transport_common.c
@@ -974,6 +974,22 @@ static u32 virtio_transport_tx_buf_size(struct virtio_vsock_sock *vvs)
 	return min(vvs->peer_buf_alloc, vvs->buf_alloc);
 }
 
+/* The peer may have a smaller buffer and stop before SO_RCVLOWAT is reached.
+ * Don't wait for more than it can send without a credit update.
+ */
+static bool virtio_transport_is_readable(struct vsock_sock *vsk, size_t target)
+{
+	struct virtio_vsock_sock *vvs = vsk->trans;
+	s64 data = vsock_stream_has_data(vsk);
+	size_t window;
+
+	spin_lock_bh(&vvs->tx_lock);
+	window = virtio_transport_tx_buf_size(vvs);
+	spin_unlock_bh(&vvs->tx_lock);
+
+	return data > 0 && data >= min(target, window);
+}
+
 int
 virtio_transport_seqpacket_enqueue(struct vsock_sock *vsk,
 				   struct msghdr *msg,
@@ -1107,7 +1123,7 @@ virtio_transport_notify_poll_in(struct vsock_sock *vsk,
 				size_t target,
 				bool *data_ready_now)
 {
-	*data_ready_now = vsock_stream_has_data(vsk) >= target;
+	*data_ready_now = virtio_transport_is_readable(vsk, target);
 
 	return 0;
 }
@@ -1602,7 +1618,9 @@ virtio_transport_recv_connected(struct sock *sk,
 			vsock_remove_sock(vsk);
 			break;
 		}
-		vsock_data_ready(sk);
+		if (virtio_transport_is_readable(vsk, sk->sk_rcvlowat) ||
+		    sock_flag(sk, SOCK_DONE))
+			sk->sk_data_ready(sk);
 		return err;
 	case VIRTIO_VSOCK_OP_CREDIT_REQUEST:
 		virtio_transport_send_credit_update(vsk);

---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20270101-gift-53-0101-121718-c02e892baa6e

Best regards,
--  
Rahul Kumar Rai <learn.rahul.rai@gmail.com>

