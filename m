From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Fri, 11 Dec 2026 16:58:24 +0700
Subject: =?utf-8?q?=5BPATCH_net=5D_vsock/virtio=3A_account_TX_skbs_to_the?=
 =?utf-8?q?_sender=E2=80=99s_memcg?=
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-vsock-l2-v1-1-762f8b038216@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgtNlA5eRRwkRg1KK62IUHp3i
 +ODz8+QJKokGJoMUR5NGnwFtg3wPvtNjC7VQJYcEqJ5UuDDnGTYOlqxR+ZOoOZXlFXffzWClxu
 mUj5MMoZ9XwAAAA==
X-Change-ID: 20261211-vsock-l2-c062f141cc3e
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
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796983106; l=2931;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=5/vffhcO9PWjpYMlmfNqtPoZuRAVocpcFHWAGOFil6o=;
 b=bcdMCboiv0YVPAf8P/q1chyh8cfWYCc27jQBMddiIJI0512c5r4DjpKm2FDuVD8KQwstNutnd
 irMyHwiijNjC+AD0Vb9taDQ/iKByxKhwKfATCFENBj1TP1GtlhyzrBC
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

Allocate using GFP_KERNEL_ACCOUNT instead, so the memory is accounted to
the sending task's cgroup and limited by it, as AF_UNIX and pipe buffers
already do. This fix doesn't add a cap so a task without a memcg limit
could still queue up to the buffer size per direction.

This issue was found with the help of Claude Code and confirmed with a
reproducer.

Fixes: 06a8fc78367d ("VSOCK: Introduce virtio_vsock_common.ko")
Cc: stable@vger.kernel.org
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
This was found with the help of Claude Code while reviewing the vsock
buffer size and credit handling, and confirmed with a reproducer on
v6.12.121 (KASAN build). The code is unchanged in current net.

Testing on net (7da4f133091d) and v6.12.121 with this patch:
- the reproducer is now stopped by the memcg OOM killer at memory.max,
  and memory.current follows the queued data
- tools/testing/vsock/vsock_test over loopback: 44/44 on net (test 33
  only prints a G2H transport notice) and 26/26 on v6.12.121, where all
  26 also pass without the patch
- checkpatch.pl --strict and a W=1 build are clean

A reproducer is available. I am sending it to the vsock maintainers
privately.

Not covered: skbs allocated by the vhost worker for guest to host
traffic, which take a different path.

An alternative fix would be to cap SO_VM_SOCKETS_BUFFER_SIZE and
SO_VM_SOCKETS_BUFFER_MAX_SIZE for callers without CAP_NET_ADMIN. That
could break users who raise vsock buffers for throughput, so I went
with accounting, but I can switch if you prefer the cap.
---
 net/vmw_vsock/virtio_transport_common.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/vmw_vsock/virtio_transport_common.c b/net/vmw_vsock/virtio_transport_common.c
index 1e762a480df49..ab90046a038c7 100644
--- a/net/vmw_vsock/virtio_transport_common.c
+++ b/net/vmw_vsock/virtio_transport_common.c
@@ -227,7 +227,7 @@ static struct sk_buff *virtio_transport_alloc_skb(struct virtio_vsock_pkt_info *
 	if (!zcopy)
 		skb_len += payload_len;
 
-	skb = virtio_vsock_alloc_skb(skb_len, GFP_KERNEL);
+	skb = virtio_vsock_alloc_skb(skb_len, GFP_KERNEL_ACCOUNT);
 	if (!skb)
 		return NULL;
 

---
base-commit: 7da4f133091d83bfe59d83ba2f82a313e3713bfd
change-id: 20261211-vsock-l2-c062f141cc3e

Best regards,
-- 
Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>

