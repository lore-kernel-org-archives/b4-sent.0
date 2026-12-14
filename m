From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Tue, 15 Dec 2026 00:36:01 +0700
Subject: [PATCH net v3 2/4] vsock/virtio: charge the skb built by receive
 queue collapse
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-vsock-l2-v3-2-5baf349c006b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269778; l=2516;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=tWGsn+GVzoj5eA8rdhVcX58j5Aq86Kgs+biu1gyLHmk=;
 b=7WPkEwYv4RbylfGJFkJU87deFlxUZVDsWofrXdthbMFfjf7HQswGJhFMT+8fn1P03ZiL+xYYn
 Z4oyXrq4WQBAyss+KGMQZbf5v9LNNHL2840i66pzay36c+JLM/oCmzM
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

virtio_transport_collapse_rx_queue() runs when a socket's receive queue
reaches buf_alloc / SKB_TRUESIZE(0) skbs. It copies the data of small
queued skbs into a new linear skb, allocated with GFP_KERNEL, and frees
the originals. Now that queued data skbs are charged to a memcg, freeing
them uncharges that memcg while the copy stays in memory uncharged.

Allocate the copy with GFP_KERNEL_ACCOUNT, so it is charged to the
context delivering the packet. For vhost that is the device owner, the
same memcg the queued skbs from the guest are charged to. Loopback and
the virtio guest driver deliver from a kworker, which has no memcg, so
there the copy stays uncharged as before. That undercounts but doesn't
get around the limit: collapse frees little more than room for the next
packet, so the queue stays near its cap, mostly small charged skbs of at
least SKB_TRUESIZE(0) each, while the copies hold at most the queued
data, which credit limits to buf_alloc. So they can't grow past roughly
what the same socket keeps charged.

The allocation shouldn't reclaim hard or invoke the memcg OOM killer
while holding the socket lock (and, for vhost, the vq mutex), so add
__GFP_NORETRY and __GFP_NOWARN. If the allocation or the charge fails,
collapse stops and the queue is left as it is, as when there is nothing
to merge: the new packet is queued if it fits, or refused as before.

Fixes: 2a12c05aef213 ("vsock/virtio: collapse receive queue under memory pressure")
Cc: stable@vger.kernel.org
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
 net/vmw_vsock/virtio_transport_common.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/net/vmw_vsock/virtio_transport_common.c b/net/vmw_vsock/virtio_transport_common.c
index 198ddf6765dd1..cbd69fb8bf4fa 100644
--- a/net/vmw_vsock/virtio_transport_common.c
+++ b/net/vmw_vsock/virtio_transport_common.c
@@ -541,8 +541,15 @@ virtio_transport_collapse_rx_queue(struct virtio_vsock_sock *vvs,
 				goto next;
 			}
 
+			/* The merged skb replaces charged ones, so charge it
+			 * too, to the context delivering the packet (for vhost,
+			 * the device owner). Failing is fine: the queue is
+			 * just left as it is.
+			 */
 			new_skb = virtio_vsock_alloc_linear_skb(alloc_size +
-					VIRTIO_VSOCK_SKB_HEADROOM, GFP_KERNEL);
+					VIRTIO_VSOCK_SKB_HEADROOM,
+					GFP_KERNEL_ACCOUNT | __GFP_NORETRY |
+					__GFP_NOWARN);
 			if (!new_skb)
 				break;
 

-- 
2.56.0

