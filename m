From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Tue, 15 Dec 2026 00:36:03 +0700
Subject: [PATCH net v3 4/4] vhost/vsock: account guest TX skbs to the
 device owner's memcg
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-vsock-l2-v3-4-5baf349c006b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269778; l=5584;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=jvTQc9qk1BpjTwCjwQnfJef+rQIAEAqqIsf9sXbsMio=;
 b=uh81gcz8bL+OTwxkRNnR3OmaFSo1NQa+WNywoLd9mzUZuBChd9diaUd/lr9f9/qfzkrJvCkh9
 ytDSVmrOzqSDJ9oaLq5l346h+pow4VsTH3TDbek2mGYvhLYND+Cs0qk
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vhost_vsock_alloc_skb() allocates the skb for every packet the guest
sends with GFP_KERNEL. Data skbs stay on the host socket's rx_queue
until the host application reads them, limited only by the receiver's
buf_alloc, and are not charged to any memcg.

Allocate data packets (OP_RW, including empty ones) with
GFP_KERNEL_ACCOUNT. The allocation runs in the vhost worker, which is a
thread of the device owner (or, in kthread mode, runs with the owner's
memcg active after the previous patch), so the memory is charged to the
owner's memcg, usually the VMM's, matching the TX side. Control packets
are not queued and stay uncharged.

The allocation runs with the TX vq mutex held, so it must not reclaim
hard or invoke the memcg OOM killer there. Use __GFP_NORETRY and
__GFP_NOWARN. Since __GFP_NORETRY gives up early on high-order pages, a
linear skb larger than a page that fails is retried with order-0
frags, so fragmentation alone doesn't fail it.

If the charge still fails, the packet can't be delivered. Instead of
dropping it silently, reset the connection, as
virtio_transport_recv_connected() does when a packet can't be queued:
send an RST to the guest, and give the host socket an RST in place of
the data. The descriptor is completed as usual. The host application
sees this as a reset by the peer (end of stream), not ENOBUFS, since
that would need a new flag through the common receive path.

Fixes: 433fc58e6bf2 ("VSOCK: Introduce vhost_vsock.ko")
Cc: stable@vger.kernel.org
Reported-by: Bobby Eshleman <bobbyeshleman@meta.com>
Closes: https://lore.kernel.org/all/axyPnjL3LdXPtPBz@devvm29614.prn0.facebook.com/
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
 drivers/vhost/vsock.c | 74 ++++++++++++++++++++++++++++++++++++++++++++++-----
 1 file changed, 68 insertions(+), 6 deletions(-)

diff --git a/drivers/vhost/vsock.c b/drivers/vhost/vsock.c
index 9948cd2314c7a..d9ee9e1c7adfb 100644
--- a/drivers/vhost/vsock.c
+++ b/drivers/vhost/vsock.c
@@ -358,8 +358,49 @@ vhost_transport_cancel_pkt(struct vsock_sock *vsk)
 	return ret;
 }
 
+/* The payload of a guest data packet could not be charged to the device
+ * owner's memcg. Like virtio_transport_recv_connected() does when a packet
+ * cannot be queued, reset the connection instead of losing data silently:
+ * send an RST to the guest and hand the host socket an RST in place of the
+ * data. Only reply to correctly addressed packets, so a guest cannot make
+ * us send resets on behalf of another CID.
+ */
 static struct sk_buff *
-vhost_vsock_alloc_skb(struct vhost_virtqueue *vq,
+vhost_vsock_reset_nomem(struct vhost_vsock *vsock, struct virtio_vsock_hdr *hdr)
+{
+	struct virtio_vsock_hdr *rhdr;
+	struct sk_buff *skb, *reply;
+
+	if (le64_to_cpu(hdr->src_cid) == vsock->guest_cid &&
+	    le64_to_cpu(hdr->dst_cid) == vhost_transport_get_local_cid()) {
+		reply = virtio_vsock_alloc_skb(sizeof(*rhdr), GFP_KERNEL);
+		if (reply) {
+			rhdr = virtio_vsock_hdr(reply);
+			memset(rhdr, 0, sizeof(*rhdr));
+			rhdr->src_cid = hdr->dst_cid;
+			rhdr->src_port = hdr->dst_port;
+			rhdr->dst_cid = hdr->src_cid;
+			rhdr->dst_port = hdr->src_port;
+			rhdr->type = hdr->type;
+			rhdr->op = cpu_to_le16(VIRTIO_VSOCK_OP_RST);
+			virtio_vsock_skb_set_reply(reply);
+			vhost_transport_send_pkt(reply, vsock->net);
+		}
+	}
+
+	skb = virtio_vsock_alloc_skb(sizeof(*hdr), GFP_KERNEL);
+	if (!skb)
+		return NULL;
+
+	hdr->op = cpu_to_le16(VIRTIO_VSOCK_OP_RST);
+	hdr->len = 0;
+	hdr->flags = 0;
+	memcpy(virtio_vsock_hdr(skb), hdr, sizeof(*hdr));
+	return skb;
+}
+
+static struct sk_buff *
+vhost_vsock_alloc_skb(struct vhost_vsock *vsock, struct vhost_virtqueue *vq,
 		      unsigned int out, unsigned int in)
 {
 	struct virtio_vsock_hdr hdr;
@@ -395,10 +436,31 @@ vhost_vsock_alloc_skb(struct vhost_virtqueue *vq,
 	if (payload_len > len - sizeof(hdr))
 		return NULL;
 
-	/* Allocate only for the payload declared in the header. */
-	skb = virtio_vsock_alloc_skb(payload_len + sizeof(hdr), GFP_KERNEL);
-	if (!skb)
-		return NULL;
+	/* Allocate only for the payload declared in the header. Charge data
+	 * packets, including empty ones, since they can be queued on the
+	 * receiving socket. Control packets are not charged, as on the TX
+	 * side. The charge must not reclaim hard or OOM-kill in the owner's
+	 * memcg while we hold the vq mutex: if it fails, reset the connection.
+	 */
+	if (le16_to_cpu(hdr.op) == VIRTIO_VSOCK_OP_RW) {
+		gfp_t gfp = GFP_KERNEL_ACCOUNT | __GFP_NORETRY | __GFP_NOWARN;
+
+		skb = virtio_vsock_alloc_skb(payload_len + sizeof(hdr), gfp);
+		/* A linear skb can need a high-order page, which
+		 * __GFP_NORETRY gives up on early. Retry with order-0
+		 * frags so fragmentation alone doesn't reset the connection.
+		 */
+		if (!skb && payload_len > SKB_WITH_OVERHEAD(PAGE_SIZE))
+			skb = __virtio_vsock_alloc_skb_with_frags(VIRTIO_VSOCK_SKB_HEADROOM,
+								  payload_len, gfp);
+		if (!skb)
+			return vhost_vsock_reset_nomem(vsock, &hdr);
+	} else {
+		skb = virtio_vsock_alloc_skb(payload_len + sizeof(hdr),
+					     GFP_KERNEL);
+		if (!skb)
+			return NULL;
+	}
 
 	memcpy(virtio_vsock_hdr(skb), &hdr, sizeof(hdr));
 
@@ -572,7 +634,7 @@ static void vhost_vsock_handle_tx_kick(struct vhost_work *work)
 			break;
 		}
 
-		skb = vhost_vsock_alloc_skb(vq, out, in);
+		skb = vhost_vsock_alloc_skb(vsock, vq, out, in);
 		if (!skb) {
 			vq_err(vq, "Faulted on pkt\n");
 			continue;

-- 
2.56.0

