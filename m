From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Tue, 15 Dec 2026 00:36:02 +0700
Subject: [PATCH net v3 3/4] vhost/vsock: charge the TX worker's allocations
 to the owner in kthread mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-vsock-l2-v3-3-5baf349c006b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269778; l=2753;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=M6lkfqi83e8ANIb15voVDXiAr7qMBOCY7BwS+nw9Abk=;
 b=AaG7EdL+t17XaXDgTcwyspejasrCokY6q3p8MlqlLLOlI6UDtW2nWWYA+PqbrFCLqdaSuPTiv
 2q/PghplPfvD4b199a0kv4oH9Q8n6o378rntfEu1AexntxC8387N9VK
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the vhost device owner disables fork_owner with
VHOST_SET_FORK_FROM_OWNER (CONFIG_VHOST_ENABLE_FORK_OWNER_CONTROL), the
worker is a kthread that only borrows the owner's mm. Kernel threads
have no objcg, so __GFP_ACCOUNT allocations made by the worker are not
charged to any memcg. In the default vhost_task mode the worker is a
thread of the owner and is charged like the owner.

In vhost_vsock_handle_tx_kick(), when running in a kthread, take the
owner's memcg from its mm and make it the active memcg for the duration
of the handler, so allocations made while delivering guest packets
(the skbs charged by the next patch, and receive queue collapse) are
charged the same way in both modes.

Tested with a program that drives /dev/vhost-vsock as the guest, with
fork_owner disabled: without this patch, 512 MB stayed queued on a host
socket while memory.current of the owner's memcg stayed at 2 MB. With
the series applied, memory.current follows the queue up to memory.max,
as in vhost_task mode.

Fixes: 7d9896e9f6d0 ("vhost: Reintroduce kthread API and add mode selection")
Cc: stable@vger.kernel.org
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
 drivers/vhost/vsock.c | 19 +++++++++++++++++++
 1 file changed, 19 insertions(+)

diff --git a/drivers/vhost/vsock.c b/drivers/vhost/vsock.c
index 88a310390eb0a..9948cd2314c7a 100644
--- a/drivers/vhost/vsock.c
+++ b/drivers/vhost/vsock.c
@@ -15,6 +15,8 @@
 #include <linux/virtio_vsock.h>
 #include <linux/vhost.h>
 #include <linux/hashtable.h>
+#include <linux/memcontrol.h>
+#include <linux/sched/mm.h>
 
 #include <net/af_vsock.h>
 #include "vhost.h"
@@ -522,9 +524,21 @@ static void vhost_vsock_handle_tx_kick(struct vhost_work *work)
 						 dev);
 	int head, pkts = 0, total_len = 0;
 	unsigned int out, in;
+	struct mem_cgroup *memcg = NULL, *old_memcg = NULL;
+	bool kthread = current->flags & PF_KTHREAD;
 	struct sk_buff *skb;
 	bool added = false;
 
+	/* A kthread worker (fork_owner disabled) has no memcg of its own, so
+	 * charge the device owner explicitly, as the vhost_task worker is
+	 * charged implicitly. This covers the skbs allocated here and any
+	 * receive-queue collapse done while delivering them.
+	 */
+	if (kthread) {
+		memcg = get_mem_cgroup_from_mm(vsock->dev.mm);
+		old_memcg = set_active_memcg(memcg);
+	}
+
 	mutex_lock(&vq->mutex);
 
 	if (!vhost_vq_get_backend(vq))
@@ -590,6 +604,11 @@ static void vhost_vsock_handle_tx_kick(struct vhost_work *work)
 
 out:
 	mutex_unlock(&vq->mutex);
+
+	if (kthread) {
+		set_active_memcg(old_memcg);
+		mem_cgroup_put(memcg);
+	}
 }
 
 static void vhost_vsock_handle_rx_kick(struct vhost_work *work)

-- 
2.56.0

