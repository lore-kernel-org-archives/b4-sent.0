From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Sun, 13 Dec 2026 10:06:23 +0700
Subject: [PATCH net v2 2/2] vhost/vsock: account guest TX skbs to the
 device owner's memcg
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-vsock-l2-v2-2-90822a0ee463@gmail.com>
References: <20261213-vsock-l2-v2-0-90822a0ee463@gmail.com>
In-Reply-To: <20261213-vsock-l2-v2-0-90822a0ee463@gmail.com>
To: Stefan Hajnoczi <stefanha@redhat.com>, 
 Stefano Garzarella <sgarzare@redhat.com>, 
 Bobby Eshleman <bobbyeshleman@meta.com>, 
 "Michael S. Tsirkin" <mst@redhat.com>, Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Xuan Zhuo <xuanzhuo@linux.alibaba.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: virtualization@lists.linux.dev, kvm@vger.kernel.org, 
 netdev@vger.kernel.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797131191; l=1769;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=sxG8kuD+Ir9sZ6NcCa60zUcQ4rR/6Z8k5i2Ey5SPWQ4=;
 b=IaHCSu8OJJuno/33dwNNESyyheje4CpmuICX5A12sdoaYYB6zAnrwJK9BolGeuJ+JzZ5+Fcvu
 Lvf5xfNDaa1A8DjhhviQ+H9Q47X03wmg3e8G8KvUQFNmzFnP3OZ+qoW
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vhost_vsock_alloc_skb() allocates the skb for every packet the guest
sends with GFP_KERNEL. These skbs stay on the host socket's rx_queue
until the host application reads them, limited only by the receiver's
buf_alloc, and are not charged to any memcg.

Allocate them with GFP_KERNEL_ACCOUNT. The allocation runs in the vhost
worker, which belongs to the device owner, so the memory is charged to
the owner's memcg (usually the VMM), matching the TX side change in the
previous patch.

As in the previous patch, only packets that carry payload are charged,
so a guest's control packets are never dropped because the owner's
memcg is full.

Fixes: 433fc58e6bf2 ("VSOCK: Introduce vhost_vsock.ko")
Cc: stable@vger.kernel.org
Reported-by: Bobby Eshleman <bobbyeshleman@meta.com>
Closes: https://lore.kernel.org/all/axyPnjL3LdXPtPBz@devvm29614.prn0.facebook.com/
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
 drivers/vhost/vsock.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/vhost/vsock.c b/drivers/vhost/vsock.c
index 88a310390eb0a..9e6a960fb1924 100644
--- a/drivers/vhost/vsock.c
+++ b/drivers/vhost/vsock.c
@@ -393,8 +393,11 @@ vhost_vsock_alloc_skb(struct vhost_virtqueue *vq,
 	if (payload_len > len - sizeof(hdr))
 		return NULL;
 
-	/* Allocate only for the payload declared in the header. */
-	skb = virtio_vsock_alloc_skb(payload_len + sizeof(hdr), GFP_KERNEL);
+	/* Allocate only for the payload declared in the header, and only
+	 * charge packets that carry payload, as on the TX side.
+	 */
+	skb = virtio_vsock_alloc_skb(payload_len + sizeof(hdr),
+				     payload_len ? GFP_KERNEL_ACCOUNT : GFP_KERNEL);
 	if (!skb)
 		return NULL;
 

-- 
2.56.0

