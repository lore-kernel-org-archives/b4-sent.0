From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Tue, 15 Dec 2026 00:36:00 +0700
Subject: =?utf-8?q?=5BPATCH_net_v3_1/4=5D_vsock/virtio=3A_account_TX_skbs?=
 =?utf-8?q?_to_the_sender=E2=80=99s_memcg?=
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261215-vsock-l2-v3-1-5baf349c006b@gmail.com>
References: <20261215-vsock-l2-v3-0-5baf349c006b@gmail.com>
In-Reply-To: <20261215-vsock-l2-v3-0-5baf349c006b@gmail.com>
To: Stefan Hajnoczi <stefanha@redhat.com>, 
 Stefano Garzarella <sgarzare@redhat.com>, 
 Bobby Eshleman <bobbyeshleman@meta.com>, 
 "Michael S. Tsirkin" <mst@redhat.com>, Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Xuan Zhuo <xuanzhuo@linux.alibaba.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: Claudio Imbrenda <imbrenda@linux.ibm.com>, Cindy Lu <lulu@redhat.com>, 
 virtualization@lists.linux.dev, kvm@vger.kernel.org, netdev@vger.kernel.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269778; l=2259;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=0N9jmHCpM947iAmZ84v6C1Bx74qXYozj/JXKZ+igSKg=;
 b=5sTjtAfhZgT5/uphXgOLHWkJpNkA2HknZXvZpl+Na7nYTprg0y4OWRPlc24PhoHU0jSVV92jz
 UyOyjvRDcx+CJkr5J+FnuxO9Qinmvznj1nsi5TEaC94Nt+eQs+pusAV
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

virtio_transport_alloc_skb() allocates every packet with GFP_KERNEL, so
the memory is not accounted to any memory cgroup. A socket's receive
buffer can be raised to VIRTIO_VSOCK_MAX_BUF_SIZE (4 GiB - 1) with
SO_VM_SOCKETS_BUFFER_SIZE, which needs no privilege, and the sender can
keep sending until the buffer is full. If the receiver never reads, the
queued skbs stay in kernel memory which the sender's cgroup never sees,
so an unprivileged task can hold far more memory than its memory.max
allows.

Allocate data packets using GFP_KERNEL_ACCOUNT instead, so the memory is
accounted to the sending task's cgroup and limited by it, as AF_UNIX and
pipe buffers already do. This fix doesn't add a cap so a task without a
memcg limit could still queue up to the buffer size per direction.

All data packets (VIRTIO_VSOCK_OP_RW) are charged, including empty ones,
since any of them can be queued on the receiver. Control packets (credit
update, shutdown, reset, response) are never queued, and failing them at
the memcg limit could stall a sender waiting for credit or leave a
connection half-open, so they stay uncharged.

This issue was found with the help of Claude Code and confirmed with a
reproducer.

Fixes: 06a8fc78367d ("VSOCK: Introduce virtio_vsock_common.ko")
Cc: stable@vger.kernel.org
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
 net/vmw_vsock/virtio_transport_common.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/net/vmw_vsock/virtio_transport_common.c b/net/vmw_vsock/virtio_transport_common.c
index 1e762a480df49..198ddf6765dd1 100644
--- a/net/vmw_vsock/virtio_transport_common.c
+++ b/net/vmw_vsock/virtio_transport_common.c
@@ -227,7 +227,12 @@ static struct sk_buff *virtio_transport_alloc_skb(struct virtio_vsock_pkt_info *
 	if (!zcopy)
 		skb_len += payload_len;
 
-	skb = virtio_vsock_alloc_skb(skb_len, GFP_KERNEL);
+	/* Only charge data packets. Control packets (credit update,
+	 * shutdown, reset, response) must not fail because the memcg is full.
+	 */
+	skb = virtio_vsock_alloc_skb(skb_len,
+				     info->op == VIRTIO_VSOCK_OP_RW ?
+				     GFP_KERNEL_ACCOUNT : GFP_KERNEL);
 	if (!skb)
 		return NULL;
 

-- 
2.56.0

